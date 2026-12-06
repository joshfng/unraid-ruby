# frozen_string_literal: true

module Unraid
  module Resources
    class Docker < Base
      FIELDS = %w[id names image state status autoStart isUpdateAvailable webUiUrl].freeze
      ACTIONS = %i[start stop restart pause unpause].freeze

      def containers(fields: FIELDS)
        query("query { docker { containers { #{selection(fields)} } } }").dig(:docker, :containers) || []
      end

      def container(id_or_name, fields: FIELDS)
        id = resolve_id(id_or_name)
        query("query($id: PrefixedID!) { docker { container(id: $id) { #{selection(fields)} } } }", id: id)
          .dig(:docker, :container) || raise(NotFoundError, "container not found: #{id_or_name}")
      end

      # Finds a container by name, with or without the leading slash Docker adds.
      def find(name)
        wanted = name.to_s.delete_prefix("/")
        containers(fields: %w[id names state]).find do |c|
          c[:names].any? { |n| n.delete_prefix("/") == wanted }
        end
      end

      ACTIONS.each do |action|
        define_method(action) do |id_or_name|
          mutate_container(action, id_or_name)
        end
      end

      def update(id_or_name)
        mutate_container(:updateContainer, id_or_name)
      end

      def remove(id_or_name, with_image: false)
        query(<<~GQL, id: resolve_id(id_or_name), withImage: with_image).dig(:docker, :removeContainer)
          mutation($id: PrefixedID!, $withImage: Boolean) { docker { removeContainer(id: $id, withImage: $withImage) } }
        GQL
      end

      def logs(id_or_name, tail: 100, since: nil)
        query(<<~GQL, id: resolve_id(id_or_name), tail: tail, since: since).dig(:docker, :logs)
          query($id: PrefixedID!, $tail: Int, $since: DateTime) {
            docker { logs(id: $id, tail: $tail, since: $since) { containerId lines { timestamp message } cursor } }
          }
        GQL
      end

      def networks
        query("query { docker { networks { id name driver scope } } }").dig(:docker, :networks) || []
      end

      def update_statuses
        query("query { docker { containerUpdateStatuses { name updateStatus } } }")
          .dig(:docker, :containerUpdateStatuses) || []
      end

      private

      def mutate_container(field, id_or_name)
        query(<<~GQL, id: resolve_id(id_or_name)).dig(:docker, field)
          mutation($id: PrefixedID!) { docker { #{field}(id: $id) { #{FIELDS.join(' ')} } } }
        GQL
      end

      # PrefixedIDs contain a colon and raw Docker IDs are hex; anything else is a container name.
      def resolve_id(id_or_name)
        return id_or_name if id_or_name.to_s.include?(":") || id_or_name.to_s.match?(/\A\h{12,64}\z/)

        find(id_or_name)&.fetch(:id) || raise(NotFoundError, "container not found: #{id_or_name}")
      end
    end
  end
end
