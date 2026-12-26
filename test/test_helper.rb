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

class ActiveSupport::TestCase
  parallelize(workers: 1)

  # Legacy tests predate mandatory management email verification. Keep their
  # default users verified while verification-specific tests opt out explicitly.
  def after_setup
    super
    User.where(email_verified_at: nil).update_all(email_verified_at: Time.current)
  end
end
