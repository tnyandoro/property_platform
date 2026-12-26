module Geocoding
  class Service
    def initialize(provider: Provider.build)
      @provider = provider
    end

    def geocode(service_area)
      return if @provider.nil?

      address = address_for(service_area)
      return if address.blank?

      @provider.geocode(address)
    end

    private

    def address_for(service_area)
      locality = [
        service_area.suburb,
        service_area.city,
        service_area.region,
        service_area.postal_code
      ].compact_blank

      return if locality.empty?

      [
        *locality,
        service_area.country.name,
        service_area.country.iso_code
      ].compact_blank.join(", ")
    end
  end
end
