# frozen_string_literal: true

require "json"
require "uri"

module Unraid
  # GraphQL client for the Unraid API (built into Unraid OS 7.2+).
  #
  #   client = Unraid::Client.new(url: "http://tower.local", api_key: ENV["UNRAID_API_KEY"])
  #   client.docker.containers
  class Client
    attr_reader :endpoint

    def initialize(url: ENV.fetch("UNRAID_URL", nil), api_key: ENV.fetch("UNRAID_API_KEY", nil),
                   timeout: 30, verify_ssl: true, transport: nil)
      raise ConfigurationError, "url is required (or set UNRAID_URL)" if url.to_s.empty?
      raise ConfigurationError, "api_key is required (or set UNRAID_API_KEY)" if api_key.to_s.empty?

      @endpoint = build_endpoint(url)
      @api_key = api_key
      @transport = transport || Transport.new(timeout: timeout, verify_ssl: verify_ssl)
    end

    # Runs a raw GraphQL document and returns the `data` hash with symbol keys.
    def query(document, variables = {})
      payload = JSON.generate(query: document, variables: variables)
      status, body = @transport.post(@endpoint, payload, headers)
      handle(status, body)
    end
    alias mutate query

    def docker = @docker ||= Resources::Docker.new(self)
    def array = @array ||= Resources::Array.new(self)
    def parity = @parity ||= Resources::Parity.new(self)
    def vms = @vms ||= Resources::Vms.new(self)
    def notifications = @notifications ||= Resources::Notifications.new(self)
    def system = @system ||= Resources::System.new(self)
    def shares = @shares ||= Resources::Shares.new(self)
    def disks = @disks ||= Resources::Disks.new(self)
    def logs = @logs ||= Resources::Logs.new(self)

    def inspect = "#<#{self.class} endpoint=#{@endpoint}>"

    private

    def headers
      {
        "Content-Type" => "application/json",
        "Accept" => "application/json",
        "x-api-key" => @api_key,
        "User-Agent" => "unraid-ruby/#{VERSION}"
      }
    end

    def build_endpoint(url)
      uri = URI.parse(url.to_s.sub(%r{/+\z}, ""))
      raise ConfigurationError, "url must be http(s): #{url}" unless uri.is_a?(URI::HTTP)

      uri.path = "/graphql" unless uri.path.end_with?("/graphql")
      uri
    end

    def handle(status, body)
      raise AuthenticationError.new(status, body) if [401, 403].include?(status)

      parsed = parse(status, body)
      raise HTTPError.new(status, body) unless (200..299).cover?(status) || parsed.key?(:errors)

      raise_graphql_errors(status, body, parsed)
      parsed[:data]
    end

    def raise_graphql_errors(status, body, parsed)
      errors = parsed[:errors]
      return if errors.nil? || errors.empty?

      raise AuthenticationError.new(status, body) if auth_error?(errors)

      raise GraphQLError.new(errors, parsed[:data])
    end

    def parse(status, body)
      JSON.parse(body.to_s, symbolize_names: true)
    rescue JSON::ParserError
      raise HTTPError.new(status, body)
    end

    def auth_error?(errors)
      errors.any? { |e| %w[UNAUTHENTICATED FORBIDDEN].include?(e.dig(:extensions, :code)) }
    end
  end
end
