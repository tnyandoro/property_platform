require "test_helper"
require "minitest/mock"

class Geocoding::Providers::GoogleMapsTest < ActiveSupport::TestCase
  test "returns coordinates from a successful Google response" do
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.instance_variable_set(:@read, true)
    response.instance_variable_set(
      :@body,
      { status: "OK", results: [ { geometry: { location: { lat: -26.2041, lng: 28.0473 } } } ] }.to_json
    )
    http = Object.new
    http.define_singleton_method(:get) { |_path| response }

    result = nil
    Net::HTTP.stub(:start, ->(*_args, **_options, &block) { block.call(http) }) do
      result = Geocoding::Providers::GoogleMaps.new(api_key: "test-key").geocode("Johannesburg, South Africa")
    end

    assert_equal({ latitude: -26.2041, longitude: 28.0473 }, result)
  end

  test "returns nil when Google reports no results" do
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.instance_variable_set(:@read, true)
    response.instance_variable_set(:@body, { status: "ZERO_RESULTS", results: [] }.to_json)
    http = Object.new
    http.define_singleton_method(:get) { |_path| response }

    result = nil
    Net::HTTP.stub(:start, ->(*_args, **_options, &block) { block.call(http) }) do
      result = Geocoding::Providers::GoogleMaps.new(api_key: "test-key").geocode("Unknown Place")
    end

    assert_nil result
  end
end
