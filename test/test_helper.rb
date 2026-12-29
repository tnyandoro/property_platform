ENV["RAILS_ENV"] ||= "test"

unless ENV["SKIP_COVERAGE"] == "1"
  require "simplecov"
  SimpleCov.start do
    enable_coverage :branch
    skip "/test/"
  end
end

require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"

class ActiveSupport::TestCase
  parallelize(workers: 1)

  include ActiveJob::TestHelper
end

# Legacy tests predate mandatory management email verification. Verify test
# users when they are created so setup-time login helpers receive valid tokens.
# Verification-specific tests can opt out with skip_test_email_verification: true.
User.class_eval do
  attr_accessor :skip_test_email_verification

  after_create do
    if email_verified_at.blank? && organization_id.present? && !skip_test_email_verification
      update_column(:email_verified_at, Time.current)
    end
  end
end
