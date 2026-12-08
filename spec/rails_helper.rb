# frozen_string_literal: true

require_relative "spec_helper"
require_relative "../config/environment"
require "rspec/rails"
require "capybara/rspec"
require "factory_bot_rails"

RSpec.configure do |config|
  config.fixture_paths = [ Rails.root.join("test/fixtures") ]
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
  config.include Rails.application.routes.url_helpers
  config.include FactoryBot::Syntax::Methods
end

Dir[Rails.root.join("spec/support/**/*.rb")].sort.each { |file| require file }
