# frozen_string_literal: true

require "spec_helper"

# Every call goes through FakeTransport, which fails the example if the
# document or its variables don't validate against the Unraid schema.
RSpec.describe Unraid::Resources do
  let(:transport) { FakeTransport.new }
  let(:client) { Unraid::Client.new(url: "http://tower.local", api_key: "k", transport: transport) }
  let(:tdarr) { { id: "srv:abc123", names: ["/tdarr"], state: "RUNNING" } }

  describe Unraid::Resources::Docker do
    it "lists containers" do
      transport.reply(docker: { containers: [tdarr] })
      expect(client.docker.containers).to eq([tdarr])
    end

    it "returns empty lists when Docker is disabled" do
      transport.reply(docker: nil).reply(docker: nil).reply(docker: nil)
      expect([client.docker.containers, client.docker.networks, client.docker.update_statuses]).to eq([[], [], []])
    end

    it "raises NotFoundError for a name when Docker is disabled" do
      transport.reply(docker: nil)
      expect { client.docker.start("tdarr") }.to raise_error(Unraid::NotFoundError)
    end

    it "finds a container by name with or without a slash" do
      transport.reply(docker: { containers: [tdarr] }).reply(docker: { containers: [tdarr] })
      expect(client.docker.find("tdarr")).to eq(tdarr)
      expect(client.docker.find("/tdarr")).to eq(tdarr)
    end

    it "resolves names to ids for mutations" do
      transport.reply(docker: { containers: [tdarr] }).reply(docker: { restart: tdarr })
      expect(client.docker.restart("tdarr")).to eq(tdarr)
      expect(transport.last.variables).to eq("id" => "srv:abc123")
    end

    it "passes prefixed and raw docker ids straight through" do
      transport.reply(docker: { stop: tdarr }).reply(docker: { start: tdarr })
      client.docker.stop("srv:abc123")
      client.docker.start("0123456789abcdef")
      expect(transport.requests.size).to eq(2)
      expect(transport.last.variables).to eq("id" => "0123456789abcdef")
    end

    it "raises NotFoundError for unknown names" do
      transport.reply(docker: { containers: [] })
      expect { client.docker.stop("nope") }.to raise_error(Unraid::NotFoundError)
    end

    it "builds valid documents for every other operation" do
      id = "srv:abc123"
      client.docker.pause(id)
      client.docker.unpause(id)
      client.docker.update(id)
      client.docker.remove(id, with_image: true)
      client.docker.logs(id, tail: 10)
      client.docker.networks
      client.docker.update_statuses
      expect(transport.requests.size).to eq(7)
    end

    it "fetches one container and raises when it is missing" do
      transport.reply(docker: { container: tdarr }).reply(docker: { container: nil })
      expect(client.docker.container("srv:abc123")).to eq(tdarr)
      expect { client.docker.container("srv:gone") }.to raise_error(Unraid::NotFoundError)
    end
  end

  describe Unraid::Resources::Array do
    it "reads status and state" do
      client.array.status
      transport.reply(array: { state: "STARTED" })
      expect(client.array.state).to eq("STARTED")
    end

    it "starts with an optional decryption password and stops" do
      client.array.start(decryption_password: "pw")
      expect(transport.last.variables).to eq("input" => { "desiredState" => "START", "decryptionPassword" => "pw" })
      client.array.stop
      expect(transport.last.variables).to eq("input" => { "desiredState" => "STOP" })
    end

    it "mounts and unmounts disks" do
      client.array.mount_disk("srv:disk1")
      client.array.unmount_disk("srv:disk1")
      expect(transport.requests.size).to eq(2)
    end
  end

  describe Unraid::Resources::Parity do
    it "defaults to a non-correcting check" do
      client.parity.start
      expect(transport.last.variables).to eq("c" => false)
    end

    it "builds valid documents for every operation" do
      client.parity.status
      client.parity.history
      client.parity.pause
      client.parity.resume
      client.parity.cancel
      expect(transport.requests.size).to eq(5)
    end
  end

  describe Unraid::Resources::Vms do
    let(:vm) { { id: "srv:uuid-1", name: "cachy", state: "RUNNING" } }

    it "resolves VM names and runs every action" do
      Unraid::Resources::Vms::ACTIONS.each_key do |action|
        transport.reply(vms: { domains: [vm] })
        client.vms.public_send(action, "cachy")
        expect(transport.last.variables).to eq("id" => "srv:uuid-1")
      end
    end

    it "passes prefixed IDs through without a lookup" do
      client.vms.start("srv:uuid-1")
      expect(transport.requests.size).to eq(1)
    end

    it "raises NotFoundError for an unknown VM name" do
      transport.reply(vms: { domains: [vm] })
      expect { client.vms.start("nope") }.to raise_error(Unraid::NotFoundError)
    end

    it "returns an empty list when VMs are disabled" do
      transport.reply(vms: { domains: nil })
      expect(client.vms.list).to eq([])
    end
  end

  describe Unraid::Resources::Notifications do
    it "lists with an upcased filter" do
      client.notifications.list(type: :archive, importance: :warning, limit: 5)
      expect(transport.last.variables["filter"]).to eq(
        "type" => "ARCHIVE", "importance" => "WARNING", "limit" => 5, "offset" => 0
      )
    end

    it "creates notifications, optionally unique" do
      client.notifications.create(title: "t", subject: "s", description: "d", importance: :alert)
      expect(transport.last.query).to include("createNotification")
      client.notifications.create(title: "t", subject: "s", description: "d", unique: true)
      expect(transport.last.query).to include("notifyIfUnique")
    end

    it "rejects unknown importance" do
      expect { client.notifications.list(importance: :meh) }.to raise_error(ArgumentError)
    end

    it "builds valid documents for every other operation" do
      client.notifications.overview
      client.notifications.warnings_and_alerts
      client.notifications.archive("srv:n1")
      client.notifications.archive_all(importance: :info)
      client.notifications.archive_all
      client.notifications.delete("srv:n1", type: :archive)
      expect(transport.requests.size).to eq(6)
    end
  end

  describe "system, shares, disks and logs" do
    it "builds valid documents" do
      transport.reply(info: { versions: { core: { unraid: "7.3.4" } } })
      expect(client.system.version).to eq(unraid: "7.3.4")
      client.system.metrics
      client.system.online?
      client.system.vars
      client.system.network_interfaces
      client.shares.list
      client.disks.list
      client.disks.get("srv:sda")
      client.logs.files
      client.logs.read("/var/log/syslog", lines: 20)
      expect(transport.requests.size).to eq(10)
    end

    it "finds a share by name" do
      transport.reply(shares: [{ name: "media" }, { name: "appdata" }])
      expect(client.shares.find("appdata")).to eq(name: "appdata")
    end
  end
end
