# frozen_string_literal: true

module Unraid
  module Resources
    class System < Base
      def info
        query(<<~GQL)[:info]
          query {
            info {
              time
              os { hostname distro release kernel arch uptime }
              cpu { manufacturer brand cores threads speed speedmax }
              versions { core { unraid api kernel } }
            }
          }
        GQL
      end

      def version = info.dig(:versions, :core)

      def metrics
        query(<<~GQL)[:metrics]
          query {
            metrics {
              cpu { percentTotal }
              memory { total used free available percentTotal swapTotal swapUsed percentSwapTotal }
            }
          }
        GQL
      end

      def online? = query("query { online }")[:online]

      def vars(fields: %w[name version timeZone startArray mdState mdResync mdResyncPos])
        query("query { vars { #{selection(fields)} } }")[:vars]
      end

      def network_interfaces
        query("query { networkInterfaces { name ipAddress ipv6Address macAddress operstate status speed } }")[:networkInterfaces]
      end
    end

    class Shares < Base
      # `id` is left out: the API returns null for it on disk shares (disk1, disk2...),
      # which fails the whole query because the schema declares it non-null.
      FIELDS = %w[name comment free used size cache allocator splitLevel include exclude].freeze

      def list(fields: FIELDS) = query("query { shares { #{selection(fields)} } }")[:shares]

      def find(name) = list.find { |s| s[:name] == name }
    end

    class Disks < Base
      FIELDS = %w[id device name vendor size type interfaceType smartStatus temperature isSpinning].freeze

      def list(fields: FIELDS) = query("query { disks { #{selection(fields)} } }")[:disks]

      def get(id, fields: FIELDS)
        query("query($id: PrefixedID!) { disk(id: $id) { #{selection(fields)} } }", id: id)[:disk]
      end
    end

    class Logs < Base
      def files = query("query { logFiles { name path size modifiedAt } }")[:logFiles]

      def read(path, lines: 100, start_line: nil)
        query(<<~GQL, path: path, lines: lines, startLine: start_line)[:logFile]
          query($path: String!, $lines: Int, $startLine: Int) {
            logFile(path: $path, lines: $lines, startLine: $startLine) { path content totalLines startLine }
          }
        GQL
      end
    end
  end
end
