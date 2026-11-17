# frozen_string_literal: true

module Unraid
  class Error < StandardError; end

  class ConfigurationError < Error; end

  class ConnectionError < Error; end

  class NotFoundError < Error; end

  class HTTPError < Error
    attr_reader :status, :body

    def initialize(status, body)
      @status = status
      @body = body
      super("HTTP #{status}: #{body.to_s[0, 200]}")
    end
  end

  class AuthenticationError < HTTPError; end

  class GraphQLError < Error
    attr_reader :errors, :data

    def initialize(errors, data = nil)
      @errors = errors
      @data = data
      super(errors.map { |e| e[:message] }.join("; "))
    end

    def codes
      errors.filter_map { |e| e.dig(:extensions, :code) }
    end
  end
end
