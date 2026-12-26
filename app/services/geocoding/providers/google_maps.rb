require "net/http"
require "json"

module Geocoding
  module Providers
    class GoogleMaps
      ENDPOINT = "https://maps.googleapis.com/maps/api/geocode/json"
      OPEN_TIMEOUT = 2
      READ_TIMEOUT = 4

      def initialize(api_key:, http: Net::HTTP)
        @api_key = api_key
        @http = http
      end

      def geocode(address)
        uri = URI(ENDPOINT)
        uri.query = URI.encode_www_form(address: address, key: @api_key)

        response = @http.start(
          uri.host,
          uri.port,
          use_ssl: true,
          open_timeout: OPEN_TIMEOUT,
          read_timeout: READ_TIMEOUT
        ) do |http|
          http.get(uri.request_uri)
        end

        raise Error, "Geocoding provider returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

        payload = JSON.parse(response.body)
        case payload["status"]
        when "OK"
          location = payload.dig("results", 0, "geometry", "location")
          return nil unless location&.key?("lat") && location&.key?("lng")

          { latitude: location.fetch("lat"), longitude: location.fetch("lng") }
        when "ZERO_RESULTS"
          nil
        else
          raise Error, "Geocoding provider returned status #{payload["status"]}"
        end
      rescue JSON::ParserError, IOError, SocketError, SystemCallError, Timeout::Error => error
        raise Error, "Geocoding request failed: #{error.class}"
      end
    end
  end
end
