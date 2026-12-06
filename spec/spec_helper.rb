# frozen_string_literal: true

require "json"
require "graphql"
require "unraid"

# Unraid API schema (unraid/api v4.37.12, api/generated-schema.graphql), used to
# validate every document the client sends.
# graphql-ruby rejects deprecated non-null arguments even when they have defaults,
# so those deprecations are dropped before loading.
SCHEMA = GraphQL::Schema.from_definition(
  File.read(File.join(__dir__, "fixtures", "schema.graphql"))
      .gsub(/(\w+!\s*=\s*[^\s@)]+)\s*@deprecated\(reason:\s*"[^"]*"\)/, '\1')
)

# Records requests, validates them against SCHEMA, and replies with canned data.
class FakeTransport
  Request = Struct.new(:uri, :query, :variables, :headers)

  attr_reader :requests

  def initialize(responses = [])
    @responses = responses
    @requests = []
  end

  def reply(data = {}) = (@responses << [200, JSON.generate(data: data)]) && self

  def reply_raw(status, body) = (@responses << [status, body]) && self

  def post(uri, body, headers)
    payload = JSON.parse(body)
    @requests << Request.new(uri, payload["query"], payload["variables"], headers)
    validate!(payload["query"], payload["variables"])
    @responses.shift || [200, JSON.generate(data: {})]
  end

  def last = requests.last

  private

  def validate!(document, variables)
    query = GraphQL::Query.new(SCHEMA, document, variables: variables)
    errors = query.static_errors + query.variables.errors
    raise "invalid GraphQL:\n#{document}\n#{errors.map(&:message).join("\n")}" unless errors.empty?
  end
end

RSpec.configure do |config|
  config.expect_with(:rspec) { |c| c.syntax = :expect }
  config.disable_monkey_patching!
  config.order = :random
end
