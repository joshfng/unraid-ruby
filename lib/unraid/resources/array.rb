# frozen_string_literal: true

module Unraid
  module Resources
    class Array < Base
      DISK_FIELDS = %w[id idx name device size status temp numErrors fsSize fsFree fsUsed fsType type isSpinning].freeze

      def status(disk_fields: DISK_FIELDS)
        disks = selection(disk_fields)
        query(<<~GQL)[:array]
          query {
            array {
              state
              capacity { kilobytes { free used total } disks { free used total } }
              parities { #{disks} }
              disks { #{disks} }
              caches { #{disks} }
              parityCheckStatus { status progress errors running paused correcting speed date duration }
            }
          }
        GQL
      end

      def state = query("query { array { state } }").dig(:array, :state)

      def start(decryption_password: nil) = set_state("START", decryption_password)

      def stop = set_state("STOP", nil)

      def mount_disk(id) = disk_mutation(:mountArrayDisk, id)

      def unmount_disk(id) = disk_mutation(:unmountArrayDisk, id)

      private

      def set_state(desired, password)
        input = { desiredState: desired }
        input[:decryptionPassword] = password if password
        query(<<~GQL, input: input).dig(:array, :setState)
          mutation($input: ArrayStateInput!) { array { setState(input: $input) { state } } }
        GQL
      end

      def disk_mutation(field, id)
        query(<<~GQL, id: id).dig(:array, field)
          mutation($id: PrefixedID!) { array { #{field}(id: $id) { #{DISK_FIELDS.join(' ')} } } }
        GQL
      end
    end

    class Parity < Base
      def status
        query("query { array { parityCheckStatus { status progress errors running paused correcting speed date duration } } }")
          .dig(:array, :parityCheckStatus)
      end

      def history
        query("query { parityHistory { date duration speed status errors correcting } }")[:parityHistory]
      end

      # correct: true writes parity corrections; false is a read-only check.
      def start(correct: false)
        query("mutation($c: Boolean!) { parityCheck { start(correct: $c) } }", c: correct).dig(:parityCheck, :start)
      end

      def pause = action(:pause)
      def resume = action(:resume)
      def cancel = action(:cancel)

      private

      def action(name) = query("mutation { parityCheck { #{name} } }").dig(:parityCheck, name)
    end
  end
end
