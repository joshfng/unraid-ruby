# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unraid::Client do
  subject(:client) { described_class.new(url: "http://tower.local/", api_key: "secret", transport: transport) }

  let(:transport) { FakeTransport.new }

  describe "configuration" do
    it "appends /graphql to the base url" do
      expect(client.endpoint.to_s).to eq("http://tower.local/graphql")
    end

    it "keeps an explicit /graphql path" do
      c = described_class.new(url: "https://tower.local:8443/graphql", api_key: "k", transport: transport)
      expect(c.endpoint.to_s).to eq("https://tower.local:8443/graphql")
    end

    it "requires a url and api key" do
      expect { described_class.new(url: nil, api_key: "k") }.to raise_error(Unraid::ConfigurationError)
      expect { described_class.new(url: "http://x", api_key: "") }.to raise_error(Unraid::ConfigurationError)
    end

    it "rejects non-http urls" do
      expect { described_class.new(url: "ftp://x", api_key: "k") }.to raise_error(Unraid::ConfigurationError)
    end

    it "does not leak the api key in #inspect" do
      expect(client.inspect).not_to include("secret")
    end
  end

  describe "#query" do
    it "sends the api key header and returns symbolized data" do
      transport.reply(online: true)
      expect(client.query("query { online }")).to eq(online: true)
      expect(transport.last.headers).to include("x-api-key" => "secret", "Content-Type" => "application/json")
    end

    it "raises AuthenticationError on 401" do
      transport.reply_raw(401, "Unauthorized")
      expect { client.query("query { online }") }.to raise_error(Unraid::AuthenticationError) { |e| expect(e.status).to eq(401) }
    end

    it "raises AuthenticationError on UNAUTHENTICATED GraphQL errors" do
      transport.reply_raw(200, JSON.generate(errors: [{ message: "no", extensions: { code: "UNAUTHENTICATED" } }]))
      expect { client.query("query { online }") }.to raise_error(Unraid::AuthenticationError)
    end

    it "raises GraphQLError with messages and partial data" do
      body = JSON.generate(errors: [{ message: "boom" }, { message: "bang" }], data: { online: nil })
      transport.reply_raw(400, body)
      expect { client.query("query { online }") }.to raise_error(Unraid::GraphQLError, "boom; bang") { |e|
        expect(e.data).to eq(online: nil)
      }
    end

    it "raises HTTPError on non-JSON failures" do
      transport.reply_raw(502, "<html>bad gateway</html>")
      expect { client.query("query { online }") }.to raise_error(Unraid::HTTPError) { |e| expect(e.status).to eq(502) }
    end
  end

  describe "Unraid.new" do
    it "builds a client" do
      expect(Unraid.new(url: "http://x", api_key: "k", transport: transport)).to be_a(described_class)
    end
  end
end
