# AGENTS.md

Guidance for coding agents working on unraid-ruby. Read `README.md` for the
public API and usage.

## Layout

- `lib/unraid/client.rb`: the endpoint, auth header and GraphQL error mapping.
  This is the only place that parses responses.
- `lib/unraid/transport.rb`: the `net/http` transport. Anything with
  `post(uri, body, headers) -> [status, body]` can replace it.
- `lib/unraid/resources/*.rb`: one class per API area, all built on
  `Resources::Base`.
- `spec/fixtures/schema.graphql`: the upstream Unraid API schema, used only by
  tests.

## Ground rules

- No runtime dependencies. Use only the standard library (`net/http`, `json`,
  `uri`, `openssl`). Dev and test gems go in the `Gemfile`, not the gemspec.
- Return plain hashes and arrays with symbol keys, exactly as the API returns
  them. Don't wrap them in model objects.
- Every GraphQL document passes values as variables. Never interpolate user
  input into a query string. Only interpolate field selections and constant
  field names from the code.
- Methods that act on a container or VM accept a name or an ID. Resolve names
  through the resource's `find`.
- Destructive operations must stay explicit, with no defaults that write.
  Examples include array stop, container removal and correcting parity checks.
  `parity.start` defaults to `correct: false`.
- Keep queries small. Unraid 7.4+ limits request size and query complexity and
  blocks introspection when the Developer Sandbox is off.

## Secrets and privacy

- Never commit API keys, `.env` files, hostnames, IPs, server GUIDs or serials.
  Examples and fixtures use `tower.local` and fake IDs like `srv:abc123`.
- `Client#inspect` must never print the API key.

## Adding an endpoint

1. Find the field in `spec/fixtures/schema.graphql`, including its argument
   types and non-null markers.
2. Add a method to the matching resource class, or create a new class and
   register it in `lib/unraid.rb` and `Client`.
3. Add a spec that calls it through `FakeTransport`. The transport validates
   the document and variables against the schema and fails on any mismatch.
4. Document it in `README.md`.

## Refreshing the schema

The fixture comes from `api/generated-schema.graphql` in the `unraid/api`
repository, at the tag matching the API version on the target server. The
server reports its version via `system.version[:api]` or
`/usr/local/unraid-api/package.json`.

```console
curl -fsSL -o spec/fixtures/schema.graphql \
  https://raw.githubusercontent.com/unraid/api/v<version>/api/generated-schema.graphql
```

Update the version noted in `spec/spec_helper.rb`, then run the specs and fix
anything the new schema rejects.

## Releasing

Bump `Unraid::VERSION`, add a `## <version> - <date>` entry to `CHANGELOG.md`,
commit, then push a matching `v<version>` tag. The `Release` workflow runs the
specs, publishes to RubyGems through trusted publishing and creates the GitHub
release with the `.gem` attached.

## Verify before finishing

```console
bundle exec rake    # rspec + rubocop, both must be clean
```

Run `npx prettier --write` and `npx markdownlint-cli --fix` on any Markdown file
you changed.
