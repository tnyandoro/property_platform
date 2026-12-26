require "test_helper"

class VendorServiceAreaGeocodingJobTest < ActiveJob::TestCase
  setup do
    currency = Currency.create!(code: "TST", name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: "XT",
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )
    vendor = VendorBusiness.create!(
      business_name: "Geocoding Job #{SecureRandom.hex(3)}",
      slug: "geocoding-job-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "geocoding-job-#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789"
    )
    @area = vendor.vendor_service_areas.create!(country: country, city: "Johannesburg")
  end

  test "stores coordinates returned by the geocoding service" do
    service = Object.new
    service.define_singleton_method(:geocode) do |_area|
      { latitude: -26.2041, longitude: 28.0473 }
    end

    job = job_with_service(service)
    job.perform(@area)

    assert_equal BigDecimal("-26.2041"), @area.reload.latitude
    assert_equal BigDecimal("28.0473"), @area.longitude
  end

  test "leaves coordinates blank when the provider has no result" do
    service = Object.new
    service.define_singleton_method(:geocode) { |_area| nil }

    job_with_service(service).perform(@area)

    assert_nil @area.reload.latitude
    assert_nil @area.longitude
  end

  private

  def job_with_service(service)
    Class.new(VendorServiceAreaGeocodingJob) do
      define_method(:geocoding_service) { service }
    end.new
  end
end
