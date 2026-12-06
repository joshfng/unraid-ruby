# unraid-ruby

[![Gem Version](https://img.shields.io/gem/v/unraid)](https://rubygems.org/gems/unraid)
[![CI](https://github.com/joshfng/unraid-ruby/actions/workflows/ci.yml/badge.svg)](https://github.com/joshfng/unraid-ruby/actions/workflows/ci.yml)

A small, dependency-free Ruby client for the Unraid OS GraphQL API. The API is
built into Unraid OS 7.2 and later.

## Requirements

- Ruby 3.3 or newer. There are no runtime gems; it uses only `net/http` and
  `json`.
- Unraid OS 7.2 or newer, or the Unraid Connect plugin on older releases.
- An Unraid API key.

## Getting an API key

Create the key in the WebGUI under **Settings → Management Access → API Keys**,
or from the server's shell:

```console
unraid-api apikey --create --name ruby-client --roles ADMIN --json
```

Give it the narrowest role that works. `VIEWER` is read-only and is enough for
status and monitoring scripts.

## Installation

```ruby
# Gemfile
gem "unraid"
```

Or run `gem install unraid`. The gem is published at
[rubygems.org/gems/unraid](https://rubygems.org/gems/unraid).

## Usage

```ruby
require "unraid"

unraid = Unraid::Client.new(
  url: "http://tower.local", # /graphql is appended automatically
  api_key: ENV.fetch("UNRAID_API_KEY")
)

# With UNRAID_URL and UNRAID_API_KEY set, no arguments are needed:
unraid = Unraid.new
```

Every method returns plain hashes and arrays with symbol keys, exactly as the
API returns them.

### System

```ruby
unraid.system.version            # => { unraid: "7.3.4", api: "4.37.12", kernel: "6.12..." }
unraid.system.info               # OS, CPU, versions
unraid.system.metrics            # CPU % and memory usage
unraid.system.online?
unraid.system.vars               # selected emhttp vars; pass fields: [...] for others
unraid.system.network_interfaces
```

### Array and parity

```ruby
unraid.array.status   # state, capacity, parities, disks, caches, parity check status
unraid.array.state    # => "STARTED"
unraid.array.start(decryption_password: nil)
unraid.array.stop

unraid.parity.status
unraid.parity.history
unraid.parity.start(correct: false) # read-only check by default
unraid.parity.pause / resume / cancel
```

### Docker

You can refer to a container by name (`"tdarr"` or `"/tdarr"`), by its
prefixed API ID (`"<server>:<id>"`), or by its Docker ID.

```ruby
unraid.docker.containers                       # id names image state status autoStart ...
unraid.docker.containers(fields: %w[names state])
unraid.docker.find("tdarr")
unraid.docker.container("tdarr")
unraid.docker.start("tdarr")                   # also stop, restart, pause, unpause
unraid.docker.update("tdarr")                  # pull and recreate
unraid.docker.logs("tdarr", tail: 50)
unraid.docker.networks
unraid.docker.update_statuses
unraid.docker.remove("old-thing", with_image: true)
```

### VMs

```ruby
unraid.vms.list
unraid.vms.start("win11")    # also stop, pause, resume, force_stop, reboot, reset
```

### Notifications

```ruby
unraid.notifications.overview
unraid.notifications.list(type: :unread, importance: :warning, limit: 20)
unraid.notifications.warnings_and_alerts
unraid.notifications.create(title: "Backup", subject: "Nightly", description: "done", importance: :info)
unraid.notifications.create(..., unique: true) # skip if an identical unread one exists
unraid.notifications.archive(id)
unraid.notifications.archive_all(importance: :info)
unraid.notifications.delete(id, type: :archive)
```

### Shares, disks and logs

```ruby
unraid.shares.list
unraid.shares.find("appdata")
unraid.disks.list                  # physical disks: SMART status, temperature, spin state
unraid.logs.files
unraid.logs.read("/var/log/syslog", lines: 100)
```

### Raw GraphQL

For anything the resource classes don't cover:

```ruby
unraid.query(<<~GQL, id: "abc")
  query($id: PrefixedID!) { disk(id: $id) { name smartStatus temperature } }
GQL
```

## Options

| Option       | Default                 | Notes                                      |
| ------------ | ----------------------- | ------------------------------------------ |
| `url`        | `ENV["UNRAID_URL"]`     | Base URL or full `/graphql` URL            |
| `api_key`    | `ENV["UNRAID_API_KEY"]` | Sent as the `x-api-key` header             |
| `timeout`    | `30`                    | Open and read timeout in seconds           |
| `verify_ssl` | `true`                  | Set to `false` for self-signed HTTPS certs |
| `transport`  | `Unraid::Transport`     | Any object with `post(uri, body, headers)` |

## Errors

All errors inherit from `Unraid::Error`.

| Error                         | Raised when                                    |
| ----------------------------- | ---------------------------------------------- |
| `Unraid::ConfigurationError`  | The URL or API key is missing or invalid       |
| `Unraid::ConnectionError`     | DNS, TCP, TLS or timeout failures              |
| `Unraid::AuthenticationError` | HTTP 401/403, or `UNAUTHENTICATED`/`FORBIDDEN` |
| `Unraid::GraphQLError`        | The API returned errors (`#errors`, `#data`)   |
| `Unraid::HTTPError`           | Any other non-2xx or non-JSON response         |
| `Unraid::NotFoundError`       | A container name couldn't be resolved          |

## API limits (Unraid 7.4+)

Unraid 7.4 limits GraphQL request size and query complexity. It also blocks
schema introspection unless the Developer Sandbox is enabled. The client
doesn't use introspection, and its built-in queries are small. For very large
raw queries, split them into smaller ones.

## Development

```console
bundle install
bundle exec rake        # specs + rubocop
```

The specs never touch a real server. Every document the client sends is
validated against `spec/fixtures/schema.graphql`, which is the Unraid API's
published schema. See `AGENTS.md` for how to refresh it.

## License

MIT. See `LICENSE`.

This is an unofficial project and isn't affiliated with or endorsed by Lime
Technology, Inc. Unraid is a trademark of Lime Technology, Inc.
