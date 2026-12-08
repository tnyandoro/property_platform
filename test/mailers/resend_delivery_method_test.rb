require "test_helper"

class ResendDeliveryMethodTest < ActiveSupport::TestCase
  setup do
    @mail = Mail.new do
      from "PropaKeep <notifications@example.com>"
      to "tenant@example.com"
      subject "Lease reminder"
      body "Your lease is approaching its end date."
    end
    @mail["X-Resend-Idempotency-Key"] = "tenant-notification/123"
  end

  test "sends the message through Resend with the provider idempotency key" do
    response = http_response(Net::HTTPOK, "200", '{"id":"email_123"}')
    request = perform_with_response(response) do |http_start|
      ResendDeliveryMethod.new(api_key: "re_test_key", http_start: http_start).deliver!(@mail)
    end

    assert_equal "Bearer re_test_key", request["Authorization"]
    assert_equal "tenant-notification/123", request["Idempotency-Key"]
    payload = JSON.parse(request.body)
    assert_equal ["tenant@example.com"], payload.fetch("to")
    assert_equal "Lease reminder", payload.fetch("subject")
    assert_includes payload.fetch("text"), "approaching its end date"
  end

  test "classifies rate limiting as transient" do
    response = http_response(Net::HTTPTooManyRequests, "429", '{"message":"rate limited"}')

    error = assert_raises(ResendDeliveryMethod::TransientDeliveryError) do
      perform_with_response(response) do |http_start|
        ResendDeliveryMethod.new(api_key: "re_test_key", http_start: http_start).deliver!(@mail)
      end
    end

    assert_includes error.message, "HTTP 429"
  end

  test "classifies invalid requests as permanent" do
    response = http_response(Net::HTTPBadRequest, "400", '{"message":"invalid recipient"}')

    error = assert_raises(ResendDeliveryMethod::PermanentDeliveryError) do
      perform_with_response(response) do |http_start|
        ResendDeliveryMethod.new(api_key: "re_test_key", http_start: http_start).deliver!(@mail)
      end
    end

    assert_includes error.message, "HTTP 400"
  end

  test "classifies TLS transport failures as transient" do
    http_start = ->(*_args, **_kwargs, &_block) { raise OpenSSL::SSL::SSLError, "TLS handshake failed" }

    error = assert_raises(ResendDeliveryMethod::TransientDeliveryError) do
      ResendDeliveryMethod.new(api_key: "re_test_key", http_start: http_start).deliver!(@mail)
    end

    assert_includes error.message, "TLS handshake failed"
  end

  test "requires an API key and an idempotency key" do
    missing_api_key = ResendDeliveryMethod.new(api_key: "")
    assert_raises(ResendDeliveryMethod::PermanentDeliveryError) { missing_api_key.deliver!(@mail) }

    mail_without_idempotency_key = Mail.new do
      from "PropaKeep <notifications@example.com>"
      to "tenant@example.com"
      subject "Lease reminder"
      body "Your lease is approaching its end date."
    end
    configured_method = ResendDeliveryMethod.new(api_key: "re_test_key")
    assert_raises(ResendDeliveryMethod::PermanentDeliveryError) { configured_method.deliver!(mail_without_idempotency_key) }
  end

  private

  def perform_with_response(response)
    captured_request = nil
    http = Object.new
    http.define_singleton_method(:request) do |request|
      captured_request = request
      response
    end
    http_start = ->(*_args, **_kwargs, &block) { block.call(http) }

    yield http_start
    captured_request
  end

  def http_response(response_class, code, body)
    response = response_class.new("1.1", code, "Test")
    response.instance_variable_set(:@read, true)
    response.instance_variable_set(:@body, body)
    response
  end
end
