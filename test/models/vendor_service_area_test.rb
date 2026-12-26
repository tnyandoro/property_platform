require "test_helper"

class VendorServiceAreaTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  setup do
    currency = Currency.create!(code: "TST", name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: "XT",
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )
    @vendor = VendorBusiness.create!(
      business_name: "Coverage Services #{SecureRandom.hex(3)}",
      slug: "coverage-services-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: @country,
      contact_email: "coverage-#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789"
    )
  end

  test "creates country-wide service coverage" do
    area = @vendor.vendor_service_areas.create!(country: @country)

    assert_equal @vendor, area.vendor_business
    assert_equal @country, area.country
  end

  test "creates a specific local service area" do
    area = @vendor.vendor_service_areas.create!(
      country: @country,
      region: "Gauteng",
      city: "Johannesburg",
      suburb: "Fourways"
    )

    assert_equal "Fourways", area.suburb
    assert_equal [ area ], @vendor.vendor_service_areas.in_city("johannesburg")
  end

  test "normalizes whitespace and postal-code casing while preserving display names" do
    area = @vendor.vendor_service_areas.create!(
      country: @country,
      region: "  Gauteng   Province ",
      city: " Johannesburg   ",
      suburb: "  Fourways   Estate ",
      postal_code: "  jh  B  2191 "
    )

    assert_equal "Gauteng Province", area.region
    assert_equal "Johannesburg", area.city
    assert_equal "Fourways Estate", area.suburb
    assert_equal "JH B 2191", area.postal_code
  end

  test "converts whitespace-only location values to nil" do
    area = @vendor.vendor_service_areas.create!(
      country: @country,
      region: "   ",
      city: "\t ",
      suburb: "  "
    )

    assert_nil area.region
    assert_nil area.city
    assert_nil area.suburb
  end

  test "supports postal-code coverage and a radius" do
    area = @vendor.vendor_service_areas.create!(
      country: @country,
      city: "Johannesburg",
      postal_code: "2191",
      coverage_radius_km: 15
    )

    assert_equal BigDecimal("15"), area.coverage_radius_km
  end

  test "stores optional latitude and longitude coordinates together" do
    area = @vendor.vendor_service_areas.create!(
      country: @country,
      city: "Johannesburg",
      latitude: "-26.2041000",
      longitude: "28.0473000"
    )

    assert_equal BigDecimal("-26.2041000"), area.latitude
    assert_equal BigDecimal("28.0473000"), area.longitude
  end

  test "allows both coordinates to be blank" do
    area = @vendor.vendor_service_areas.create!(country: @country, city: "Johannesburg")

    assert_nil area.latitude
    assert_nil area.longitude
  end

  test "requires latitude and longitude to be provided together" do
    area = @vendor.vendor_service_areas.new(
      country: @country,
      city: "Johannesburg",
      latitude: -26.2041
    )

    assert_not area.valid?
    assert area.errors[:latitude].any?
  end

  test "rejects coordinates outside geographic bounds" do
    invalid_latitude = @vendor.vendor_service_areas.new(
      country: @country,
      city: "Johannesburg",
      latitude: 91,
      longitude: 28
    )
    invalid_longitude = @vendor.vendor_service_areas.new(
      country: @country,
      city: "Johannesburg",
      latitude: -26,
      longitude: 181
    )

    assert_not invalid_latitude.valid?
    assert invalid_latitude.errors[:latitude].any?
    assert_not invalid_longitude.valid?
    assert invalid_longitude.errors[:longitude].any?
  end

  test "requires a specific locality when a radius is supplied" do
    area = @vendor.vendor_service_areas.new(
      country: @country,
      region: "Gauteng",
      coverage_radius_km: 20
    )

    assert_not area.valid?
    assert area.errors[:coverage_radius_km].any?
  end

  test "rejects non-positive coverage radius" do
    area = @vendor.vendor_service_areas.new(
      country: @country,
      city: "Johannesburg",
      coverage_radius_km: 0
    )

    assert_not area.valid?
    assert area.errors[:coverage_radius_km].any?
  end

  test "allows vendors to cover multiple locations and countries" do
    second_currency = Currency.create!(code: "TSX", name: "Second Currency", symbol: "S")
    second_country = Country.create!(
      iso_code: "XY",
      name: "Second Country",
      phone_calling_code: "+998",
      default_currency: second_currency
    )

    @vendor.vendor_service_areas.create!(country: @country, city: "Johannesburg")
    @vendor.vendor_service_areas.create!(country: @country, city: "Pretoria")
    @vendor.vendor_service_areas.create!(country: second_country)

    assert_equal 3, @vendor.vendor_service_areas.count
  end

  test "database rejects duplicate locations regardless of case" do
    @vendor.vendor_service_areas.create!(
      country: @country,
      region: "Gauteng",
      city: "Johannesburg"
    )

    assert_raises(ActiveRecord::RecordNotUnique) do
      VendorServiceArea.insert_all!([ {
        id: SecureRandom.uuid,
        vendor_business_id: @vendor.id,
        country_id: @country.id,
        region: "GAUTENG",
        city: "JOHANNESBURG",
        created_at: Time.current,
        updated_at: Time.current
      } ])
    end
  end

  test "database rejects non-positive coverage radius" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorServiceArea.insert_all!([ {
        id: SecureRandom.uuid,
        vendor_business_id: @vendor.id,
        country_id: @country.id,
        city: "Johannesburg",
        coverage_radius_km: 0,
        created_at: Time.current,
        updated_at: Time.current
      } ])
    end
  end

  test "database rejects unpaired coordinates" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorServiceArea.insert_all!([ {
        id: SecureRandom.uuid,
        vendor_business_id: @vendor.id,
        country_id: @country.id,
        city: "Johannesburg",
        latitude: -26.2041,
        created_at: Time.current,
        updated_at: Time.current
      } ])
    end
  end

  test "database rejects out-of-range coordinates" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorServiceArea.insert_all!([ {
        id: SecureRandom.uuid,
        vendor_business_id: @vendor.id,
        country_id: @country.id,
        city: "Johannesburg",
        latitude: 91,
        longitude: 28,
        created_at: Time.current,
        updated_at: Time.current
      } ])
    end
  end
  test "enqueues geocoding when a local service area is created without coordinates" do
    assert_enqueued_with(job: VendorServiceAreaGeocodingJob) do
      @vendor.vendor_service_areas.create!(country: @country, city: "Johannesburg")
    end
  end

  test "does not enqueue geocoding when coordinates are supplied manually" do
    assert_no_enqueued_jobs(only: VendorServiceAreaGeocodingJob) do
      @vendor.vendor_service_areas.create!(
        country: @country,
        city: "Johannesburg",
        latitude: -26.2041,
        longitude: 28.0473
      )
    end
  end

  test "re-enqueues geocoding when a service-area address changes" do
    area = @vendor.vendor_service_areas.create!(
      country: @country,
      city: "Johannesburg",
      latitude: -26.2041,
      longitude: 28.0473
    )

    assert_enqueued_with(job: VendorServiceAreaGeocodingJob) do
      area.update!(city: "Pretoria")
    end
  end
end
