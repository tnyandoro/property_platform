class VendorServiceAreaGeocodingJob < ApplicationJob
  queue_as :default

  retry_on Geocoding::Error, wait: :polynomially_longer, attempts: 5

  def perform(service_area)
    coordinates = geocoding_service.geocode(service_area)
    return if coordinates.blank?

    service_area.update!(
      latitude: coordinates.fetch(:latitude),
      longitude: coordinates.fetch(:longitude)
    )
  end

  private

  def geocoding_service
    Geocoding::Service.new
  end
end
