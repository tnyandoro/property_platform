require "test_helper"

class Geocoding::ServiceTest < ActiveSupport::TestCase
  setup do
    currency = Currency.create!(code: "TST", name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: "XT",
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )
    vendor = VendorBusiness.create!(
      business_name: "Geocoding Services #{SecureRandom.hex(3)}",
      slug: "geocoding-services-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "geocoding-#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789"
    )
    @area = vendor.vendor_service_areas.create!(
      country: country,
      region: "Gauteng",
      city: "Johannesburg",
      suburb: "Fourways",
      postal_code: "2191"
    )
  end

  test "builds a normalized address and delegates to the configured provider" do
    provider = Object.new
    provider.define_singleton_method(:geocode) do |address|
      raise "unexpected address: #{address}" unless address == "Fourways, Johannesburg, Gauteng, 2191, Test Country, XT"

      { latitude: -26.02, longitude: 28.01 }
    end

    result = Geocoding::Service.new(provider: provider).geocode(@area)

    assert_equal({ latitude: -26.02, longitude: 28.01 }, result)
  end

  test "does not call a provider when geocoding is not configured" do
    result = Geocoding::Service.new(provider: nil).geocode(@area)

    assert_nil result
  end

  test "does not geocode a country-wide service area without locality details" do
    country_wide_area = @area.vendor_business.vendor_service_areas.create!(country: @area.country)
    provider = Object.new
    provider.define_singleton_method(:geocode) { |_address| flunk "provider should not be called" }

    result = Geocoding::Service.new(provider: provider).geocode(country_wide_area)

    assert_nil result
  end
end
