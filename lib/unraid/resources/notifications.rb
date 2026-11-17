# frozen_string_literal: true

module Unraid
  module Resources
    class Notifications < Base
      FIELDS = %w[id title subject description importance link type timestamp].freeze
      IMPORTANCE = %w[INFO WARNING ALERT].freeze

      def overview
        query(<<~GQL).dig(:notifications, :overview)
          query {
            notifications { overview { unread { info warning alert total } archive { info warning alert total } } }
          }
        GQL
      end

      # type: :unread or :archive; importance: :info, :warning, :alert or nil for all.
      def list(type: :unread, importance: nil, limit: 50, offset: 0)
        filter = { type: type.to_s.upcase, limit: limit, offset: offset }
        filter[:importance] = importance(importance) if importance
        query(<<~GQL, filter: filter).dig(:notifications, :list)
          query($filter: NotificationFilter!) { notifications { list(filter: $filter) { #{FIELDS.join(' ')} } } }
        GQL
      end

      def warnings_and_alerts
        query("query { notifications { warningsAndAlerts { #{FIELDS.join(' ')} } } }")
          .dig(:notifications, :warningsAndAlerts)
      end

      def create(title:, subject:, description:, importance: :info, link: nil, unique: false)
        input = { title: title, subject: subject, description: description, importance: importance(importance) }
        input[:link] = link if link
        field = unique ? :notifyIfUnique : :createNotification
        query(<<~GQL, input: input)[field]
          mutation($input: NotificationData!) { #{field}(input: $input) { #{FIELDS.join(' ')} } }
        GQL
      end

      def archive(id)
        query("mutation($id: PrefixedID!) { archiveNotification(id: $id) { id } }", id: id)[:archiveNotification]
      end

      def archive_all(importance: nil)
        vars = importance ? { importance: importance(importance) } : {}
        query(<<~GQL, vars)[:archiveAll]
          mutation($importance: NotificationImportance) { archiveAll(importance: $importance) { unread { total } archive { total } } }
        GQL
      end

      def delete(id, type: :unread)
        query(<<~GQL, id: id, type: type.to_s.upcase)[:deleteNotification]
          mutation($id: PrefixedID!, $type: NotificationType!) { deleteNotification(id: $id, type: $type) { unread { total } } }
        GQL
      end

      private

      def importance(value)
        v = value.to_s.upcase
        raise ArgumentError, "importance must be one of #{IMPORTANCE.join(', ')}" unless IMPORTANCE.include?(v)

        v
      end
    end
  end
end
