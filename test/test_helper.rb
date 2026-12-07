ENV["RAILS_ENV"] ||= "test"

require "simplecov"
SimpleCov.start do
  enable_coverage :branch
  skip "/test/"
end

require_relative "../config/environment"
require "rails/test_help"

class ActiveSupport::TestCase
  parallelize(workers: 1)
end