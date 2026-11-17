# frozen_string_literal: true

require "net/http"
require "openssl"

module Unraid
  # Default HTTP transport. Any object responding to #post(uri, body, headers)
  # and returning [status, body] can replace it.
  class Transport
    NETWORK_ERRORS = [
      SocketError, SystemCallError, IOError, Timeout::Error, OpenSSL::SSL::SSLError, Net::HTTPBadResponse
    ].freeze

    def initialize(timeout: 30, verify_ssl: true)
      @timeout = timeout
      @verify_ssl = verify_ssl
    end

    def post(uri, body, headers)
      request = Net::HTTP::Post.new(uri)
      headers.each { |k, v| request[k] = v }
      request.body = body

      response = connection(uri).request(request)
      [response.code.to_i, response.body]
    rescue *NETWORK_ERRORS => e
      raise ConnectionError, "#{uri}: #{e.class}: #{e.message}"
    end

    private

    def connection(uri)
      Net::HTTP.new(uri.host, uri.port).tap do |http|
        http.use_ssl = uri.scheme == "https"
        http.verify_mode = OpenSSL::SSL::VERIFY_NONE if http.use_ssl? && !@verify_ssl
        http.open_timeout = @timeout
        http.read_timeout = @timeout
      end
    end
  end
end
