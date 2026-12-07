require "test_helper"

class ResendEmailDeliveryTest < ActiveSupport::TestCase
  test "forwards the mail idempotency key to Resend" do
    original_api_key = ENV["RESEND_API_KEY"]
    ENV["RESEND_API_KEY"] = "re_test_key"

    mail = Mail.new do
      from "Estate360 <estate360@example.com>"
      to "tenant@example.com"
      subject "Invitation"
      body "Activate your tenancy"
    end
    mail["X-Resend-Idempotency-Key"] = "tenant-invitation/example/token"

    captured_request = nil
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.body = '{"id":"email_test_id"}'
    http = Object.new
    http.define_singleton_method(:request) do |request|
      captured_request = request
      response
    end

    Net::HTTP.stub(:start, ->(*_arguments, **_options, &block) { block.call(http) }) do
      ResendEmailDelivery.new.deliver!(mail)
    end

    assert_equal "tenant-invitation/example/token", captured_request["Idempotency-Key"]
  ensure
    ENV["RESEND_API_KEY"] = original_api_key
  end

  test "does not send an idempotency header when the mail has no key" do
    mail = Mail.new do
      from "Estate360 <estate360@example.com>"
      to "tenant@example.com"
      subject "Notification"
      body "An update is available"
    end

    captured_request = nil
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.body = '{"id":"email_test_id"}'
    http = Object.new
    http.define_singleton_method(:request) do |request|
      captured_request = request
      response
    end

    original_api_key = ENV["RESEND_API_KEY"]
    ENV["RESEND_API_KEY"] = "re_test_key"

    Net::HTTP.stub(:start, ->(*_arguments, **_options, &block) { block.call(http) }) do
      ResendEmailDelivery.new.deliver!(mail)
    end

    assert_nil captured_request["Idempotency-Key"]
  ensure
    ENV["RESEND_API_KEY"] = original_api_key
  end
end
