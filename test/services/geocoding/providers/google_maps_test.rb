require "test_helper"

class Geocoding::Providers::GoogleMapsTest < ActiveSupport::TestCase
  class FakeHttp
    def initialize(response)
      @response = response
    end

    def start(*_args, **_options)
      yield self
    end

    def get(_path)
      @response
    end
  end

  test "returns coordinates from a successful Google response" do
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.instance_variable_set(:@read, true)
    response.instance_variable_set(
      :@body,
      { status: "OK", results: [ { geometry: { location: { lat: -26.2041, lng: 28.0473 } } } ] }.to_json
    )

    result = Geocoding::Providers::GoogleMaps.new(
      api_key: "test-key",
      http: FakeHttp.new(response)
    ).geocode("Johannesburg, South Africa")

    assert_equal({ latitude: -26.2041, longitude: 28.0473 }, result)
  end

  test "returns nil when Google reports no results" do
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.instance_variable_set(:@read, true)
    response.instance_variable_set(:@body, { status: "ZERO_RESULTS", results: [] }.to_json)

    result = Geocoding::Providers::GoogleMaps.new(
      api_key: "test-key",
      http: FakeHttp.new(response)
    ).geocode("Unknown Place")

    assert_nil result
  end
end
