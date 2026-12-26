module Geocoding
  class Provider
    def self.build
      provider_name = ENV.fetch("GEOCODING_PROVIDER", "google").to_s.downcase
      api_key = ENV["GOOGLE_MAPS_API_KEY"].to_s

      return nil if api_key.blank? && provider_name == "google"
      raise Error, "Unsupported geocoding provider: #{provider_name}" unless provider_name == "google"

      Providers::GoogleMaps.new(api_key: api_key)
    end
  end
end
