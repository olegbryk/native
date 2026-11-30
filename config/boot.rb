ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)

local_env = File.expand_path("local_env.rb", __dir__)
require local_env if File.exist?(local_env)

require "bundler/setup" # Set up gems listed in the Gemfile.
require "bootsnap/setup" # Speed up boot time by caching expensive operations.
