require "test_helper"

class Linkwa::ClientTest < ActiveSupport::TestCase
  VALID_URLS = [
    Linkwa::Client::SANDBOX_URL,
    Linkwa::Client::LIVE_URL,
    "#{Linkwa::Client::SANDBOX_URL}/",
    "#{Linkwa::Client::LIVE_URL}/"
  ].freeze

  INVALID_URLS = [
    "http://sandbox.linkwa.co.zw/api/v1/third-party",
    "https://evil.example/api/v1/third-party",
    "https://sandbox.linkwa.co.zw.evil.example/api/v1/third-party",
    "https://sandbox.linkwa.co.zw:8443/api/v1/third-party",
    "https://user:password@sandbox.linkwa.co.zw/api/v1/third-party",
    "https://sandbox.linkwa.co.zw/api/v1/third-party?redirect=evil.example",
    "https://sandbox.linkwa.co.zw/api/v1/third-party#fragment",
    "https://sandbox.linkwa.co.zw/api/v1/other",
    "https://sandbox.linkwa.co.zw/api/v1/third-party/../other",
    "not a URL"
  ].freeze

  test "accepts the exact HTTPS sandbox and production API URLs" do
    VALID_URLS.each do |url|
      client = Linkwa::Client.new(api_key: "test-key", base_url: url)

      assert_instance_of Linkwa::Client, client
    end
  end

  test "rejects unsafe or untrusted API base URLs" do
    INVALID_URLS.each do |url|
      assert_raises(Linkwa::Client::Error, "Expected rejection for #{url}") do
        Linkwa::Client.new(api_key: "test-key", base_url: url)
      end
    end
  end

  test "rejects an invalid API base URL even when an API key is present" do
    error = assert_raises(Linkwa::Client::Error) do
      Linkwa::Client.new(api_key: "test-key", base_url: "http://evil.example")
    end

    assert_equal "Invalid Linkwa API base URL", error.message
  end

  test "exposes payment methods publicly and keeps request helpers private" do
    client = Linkwa::Client.new(
      api_key: "test-key",
      base_url: Linkwa::Client::SANDBOX_URL
    )

    assert_respond_to client, :create_payment_link
    assert_respond_to client, :payment_status
    refute_respond_to client, :request
    refute_respond_to client, :validate_base_url!
  end

  test "rejects a missing API key" do
    assert_raises(Linkwa::Client::Error) do
      Linkwa::Client.new(api_key: nil, base_url: Linkwa::Client::SANDBOX_URL)
    end
  end
end
