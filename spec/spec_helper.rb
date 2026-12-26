# frozen_string_literal: true

require "jakim"
require "webmock/rspec"
require "active_support/testing/time_helpers"

RSpec.configure do |config|
  config.include ActiveSupport::Testing::TimeHelpers
  # SPEC_NOW runs the whole suite at another moment (see bin/ci). An example's
  # own travel_to still wins.
  config.before { travel_to Time.iso8601(ENV["SPEC_NOW"]) if ENV["SPEC_NOW"] }
  config.after { travel_back }

  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
end
