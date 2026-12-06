# frozen_string_literal: true

require_relative "lib/unraid/version"

Gem::Specification.new do |spec|
  spec.name = "unraid"
  spec.version = Unraid::VERSION
  spec.authors = ["Josh Frye"]
  spec.summary = "Ruby client for the Unraid OS GraphQL API"
  spec.description = "A small, dependency-free client for the GraphQL API built into Unraid OS 7.2+: " \
                     "Docker, array, parity, VMs, notifications, system, shares, disks and logs."
  spec.homepage = "https://github.com/joshfng/unraid-ruby"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3"

  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE", "CHANGELOG.md"]
  spec.require_paths = ["lib"]
  spec.metadata = {
    "source_code_uri" => spec.homepage,
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "bug_tracker_uri" => "#{spec.homepage}/issues",
    "documentation_uri" => "https://rubydoc.info/gems/unraid",
    "rubygems_mfa_required" => "true"
  }
end
