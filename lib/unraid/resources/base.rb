# frozen_string_literal: true

module Unraid
  module Resources
    class Base
      def initialize(client)
        @client = client
      end

      def inspect = "#<#{self.class}>"

      private

      def query(document, variables = {}) = @client.query(document, variables)

      # Accepts a list of fields as an Array or a raw GraphQL selection String.
      def selection(fields)
        fields.is_a?(::Array) ? fields.join(" ") : fields.to_s
      end
    end
  end
end
