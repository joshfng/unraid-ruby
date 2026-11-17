# frozen_string_literal: true

require_relative "unraid/version"
require_relative "unraid/errors"
require_relative "unraid/transport"
require_relative "unraid/resources/base"
require_relative "unraid/resources/docker"
require_relative "unraid/resources/array"
require_relative "unraid/resources/vms"
require_relative "unraid/resources/notifications"
require_relative "unraid/resources/system"
require_relative "unraid/client"

module Unraid
  def self.new(...) = Client.new(...)
end
