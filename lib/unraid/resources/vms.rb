# frozen_string_literal: true

module Unraid
  module Resources
    class Vms < Base
      ACTIONS = { start: :start, stop: :stop, pause: :pause, resume: :resume,
                  force_stop: :forceStop, reboot: :reboot, reset: :reset }.freeze

      def list = query("query { vms { domains { id name state } } }").dig(:vms, :domains) || []

      def find(name) = list.find { |vm| vm[:name] == name }

      ACTIONS.each do |method, field|
        define_method(method) do |id_or_name|
          query("mutation($id: PrefixedID!) { vm { #{field}(id: $id) } }", id: resolve_id(id_or_name)).dig(:vm, field)
        end
      end

      private

      def resolve_id(id_or_name)
        return id_or_name if id_or_name.to_s.include?(":")

        find(id_or_name.to_s)&.fetch(:id) || raise(NotFoundError, "VM not found: #{id_or_name}")
      end
    end
  end
end
