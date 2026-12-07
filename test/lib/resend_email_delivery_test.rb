require "test_helper"

class ResendEmailDeliveryTest < ActiveSupport::TestCase
  test "forwards the mail idempotency key to Resend" do
    original_api_key = ENV["RESEND_API_KEY"]
    ENV["RESEND_API_KEY"] = "re_test_key"

    mail = build_mail
    mail["X-Resend-Idempotency-Key"] = "tenant-invitation/example/token"
    request = deliver_with_response(mail, Net::HTTPOK.new("1.1", "200", "OK"))

    assert_equal "tenant-invitation/example/token", request["Idempotency-Key"]
  ensure
    ENV["RESEND_API_KEY"] = original_api_key
  end

  test "does not send an idempotency header when the mail has no key" do
    original_api_key = ENV["RESEND_API_KEY"]
    ENV["RESEND_API_KEY"] = "re_test_key"

    request = deliver_with_response(build_mail, Net::HTTPOK.new("1.1", "200", "OK"))

    assert_nil request["Idempotency-Key"]
  ensure
    ENV["RESEND_API_KEY"] = original_api_key
  end

  test "raises a retryable error when Resend rate limits delivery" do
    original_api_key = ENV["RESEND_API_KEY"]
    ENV["RESEND_API_KEY"] = "re_test_key"
    response = Net::HTTPTooManyRequests.new("1.1", "429", "Too Many Requests")
    response.body = '{"message":"rate limit exceeded"}'

    assert_raises(ResendEmailDelivery::TransientError) do
      deliver_with_response(build_mail, response)
    end
  ensure
    ENV["RESEND_API_KEY"] = original_api_key
  end

  test "raises a retryable error for Resend server failures" do
    original_api_key = ENV["RESEND_API_KEY"]
    ENV["RESEND_API_KEY"] = "re_test_key"
    response = Net::HTTPServiceUnavailable.new("1.1", "503", "Service Unavailable")
    response.body = '{"message":"temporarily unavailable"}'

    assert_raises(ResendEmailDelivery::TransientError) do
      deliver_with_response(build_mail, response)
    end
  ensure
    ENV["RESEND_API_KEY"] = original_api_key
  end

  test "does not retry permanent Resend authentication failures" do
    original_api_key = ENV["RESEND_API_KEY"]
    ENV["RESEND_API_KEY"] = "re_test_key"
    response = Net::HTTPUnauthorized.new("1.1", "401", "Unauthorized")
    response.body = '{"message":"invalid api key"}'

    assert_raises(ResendEmailDelivery::Error) do
      deliver_with_response(build_mail, response)
    end
  ensure
    ENV["RESEND_API_KEY"] = original_api_key
  end

  private

  def build_mail
    Mail.new do
      from "Estate360 <estate360@example.com>"
      to "tenant@example.com"
      subject "Invitation"
      body "Activate your tenancy"
    end
  end

  def deliver_with_response(mail, response)
    captured_request = nil
    response_body = response.instance_variable_get(:@body) || '{"id":"email_test_id"}'
    response.define_singleton_method(:body) { response_body }

    http = Object.new
    http.define_singleton_method(:request) do |request|
      captured_request = request
      response
    end

    original_start = Net::HTTP.method(:start)
    Net::HTTP.define_singleton_method(:start) do |*_arguments, **_options, &block|
      block.call(http)
    end

    ResendEmailDelivery.new.deliver!(mail)
    captured_request
  ensure
    Net::HTTP.define_singleton_method(:start, original_start) if original_start
  end
end
