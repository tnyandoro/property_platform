class VendorServiceAreaGeocodingJob < ApplicationJob
  queue_as :default

  retry_on Geocoding::Error, wait: :polynomially_longer, attempts: 5

  def perform(service_area)
    coordinates = Geocoding::Service.new.geocode(service_area)
    return if coordinates.blank?

    service_area.update!(
      latitude: coordinates.fetch(:latitude),
      longitude: coordinates.fetch(:longitude)
    )
  end
end
