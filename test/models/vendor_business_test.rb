
require "test_helper"

class VendorBusinessTest < ActiveSupport::TestCase
  setup do
    currency = Currency.create!(
      code: Array.new(3) { ("A".."Z").to_a.sample }.join,
      name: "Test Currency",
      symbol: "T"
    )

    country = Country.create!(
      iso_code: Array.new(2) { ("A".."Z").to_a.sample }.join,
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )

    @country = country
    @registration_country = country

    @valid_attributes = {
      business_name: "Test Electrical Services",
      legal_name: "Test Electrical Services (Pty) Ltd",
      slug: "test-electrical-#{SecureRandom.hex(4)}",
      description: "Electrical installation and maintenance",
      business_type: "company",
      registration_number: "REG-#{SecureRandom.hex(4)}",
      country: @country,
      registration_country: @registration_country,
      contact_email: "contact@example.com",
      contact_phone: "+27123456789",
      status: "pending"
    }
  end

  test "creates a registered company" do
    vendor = VendorBusiness.create!(@valid_attributes)

    assert_equal "company", vendor.business_type
    assert_equal "pending", vendor.status
    assert_equal @country, vendor.country
  end

  test "allows a sole trader without registration details" do
    vendor = VendorBusiness.create!(
      @valid_attributes.except(:legal_name, :registration_number, :registration_country)
                     .merge(business_type: "sole_trader")
    )

    assert_equal "sole_trader", vendor.business_type
    assert_nil vendor.registration_number
    assert_nil vendor.registration_country
  end

  test "allows an informal service provider without registration details" do
    vendor = VendorBusiness.create!(
      @valid_attributes.except(:legal_name, :registration_number, :registration_country)
                     .merge(business_type: "informal")
    )

    assert_equal "informal", vendor.business_type
    assert_nil vendor.registration_number
  end

  test "allows a partnership" do
    vendor = VendorBusiness.create!(
      @valid_attributes.merge(business_type: "partnership")
    )

    assert_equal "partnership", vendor.business_type
  end

  test "rejects unsupported business types" do
    vendor = VendorBusiness.new(@valid_attributes.merge(business_type: "trust"))

    assert_not vendor.valid?
    assert vendor.errors[:business_type].any?
  end

  test "rejects malformed slugs" do
    vendor = VendorBusiness.new(@valid_attributes.merge(slug: "Invalid Slug"))

    assert_not vendor.valid?
    assert vendor.errors[:slug].any?
  end

  test "requires registration number and registration country together" do
    vendor = VendorBusiness.new(
      @valid_attributes.merge(registration_country: nil)
    )

    assert_not vendor.valid?
    assert vendor.errors[:registration_number].any?
  end

  test "requires verified timestamp for verified businesses" do
    vendor = VendorBusiness.new(
      @valid_attributes.merge(status: "verified", verified_at: nil)
    )

    assert_not vendor.valid?
    assert vendor.errors[:verified_at].any?
  end

  test "rejects verified timestamp for non-verified businesses" do
    vendor = VendorBusiness.new(
      @valid_attributes.merge(status: "pending", verified_at: Time.current)
    )

    assert_not vendor.valid?
    assert vendor.errors[:verified_at].any?
  end

  test "allows a verified business with verification timestamp" do
    vendor = VendorBusiness.create!(
      @valid_attributes.merge(status: "verified", verified_at: Time.current)
    )

    assert_equal "verified", vendor.status
    assert_not_nil vendor.verified_at
  end

  test "does not require unique contact emails or phone numbers" do
    first_vendor = VendorBusiness.create!(@valid_attributes)

    second_vendor = VendorBusiness.create!(
      @valid_attributes.merge(
        slug: "another-vendor-#{SecureRandom.hex(4)}",
        business_name: "Another Electrical Services",
        registration_number: "REG-#{SecureRandom.hex(4)}"
      )
    )

    assert_equal first_vendor.contact_email, second_vendor.contact_email
    assert_equal first_vendor.contact_phone, second_vendor.contact_phone
  end

  test "rejects duplicate registration numbers within the same country" do
    VendorBusiness.create!(@valid_attributes)

    duplicate = VendorBusiness.new(
      @valid_attributes.merge(
        slug: "duplicate-vendor-#{SecureRandom.hex(4)}",
        business_name: "Duplicate Electrical Services"
      )
    )

    assert_not duplicate.valid?
    assert duplicate.errors[:registration_number].any?
  end

  test "database rejects unsupported business types" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorBusiness.insert_all!([
        database_attributes.merge(
          id: SecureRandom.uuid,
          business_type: "trust"
        )
      ])
    end
  end

  test "database rejects unsupported statuses" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorBusiness.insert_all!([
        database_attributes.merge(
          id: SecureRandom.uuid,
          status: "approved"
        )
      ])
    end
  end

  test "database rejects inconsistent registration details" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorBusiness.insert_all!([
        database_attributes.merge(
          id: SecureRandom.uuid,
          registration_country_id: nil
        )
      ])
    end
  end

  test "database rejects inconsistent verification metadata" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorBusiness.insert_all!([
        database_attributes.merge(
          id: SecureRandom.uuid,
          status: "pending",
          verified_at: Time.current
        )
      ])
    end
  end

  test "database rejects malformed slugs" do
    assert_raises(ActiveRecord::StatementInvalid) do
      VendorBusiness.insert_all!([
        database_attributes.merge(
          id: SecureRandom.uuid,
          slug: "Invalid Slug"
        )
      ])
    end
  end

  test "active scope returns only verified businesses" do
    verified = VendorBusiness.create!(
      @valid_attributes.merge(
        status: "verified",
        verified_at: Time.current
      )
    )

    VendorBusiness.create!(
      @valid_attributes.merge(
        slug: "pending-#{SecureRandom.hex(4)}",
        registration_number: "REG-#{SecureRandom.hex(4)}"
      )
    )

    assert_equal [verified.id], VendorBusiness.active.pluck(:id)
  end

  test "pending_verification scope returns only pending businesses" do
    pending = VendorBusiness.create!(@valid_attributes)

    VendorBusiness.create!(
      @valid_attributes.merge(
        slug: "verified-#{SecureRandom.hex(4)}",
        registration_number: "REG-#{SecureRandom.hex(4)}",
        status: "verified",
        verified_at: Time.current
      )
    )

    assert_equal [pending.id], VendorBusiness.pending_verification.pluck(:id)
  end

  test "rejected scope returns only rejected businesses" do
    rejected = VendorBusiness.create!(
      @valid_attributes.merge(
        status: "rejected"
      )
    )

    VendorBusiness.create!(
      @valid_attributes.merge(
        slug: "pending-#{SecureRandom.hex(4)}",
        registration_number: "REG-#{SecureRandom.hex(4)}"
      )
    )

    assert_equal [rejected.id], VendorBusiness.rejected.pluck(:id)
  end

  test "suspended scope returns only suspended businesses" do
    suspended = VendorBusiness.create!(
      @valid_attributes.merge(
        status: "suspended"
      )
    )

    VendorBusiness.create!(
      @valid_attributes.merge(
        slug: "pending-#{SecureRandom.hex(4)}",
        registration_number: "REG-#{SecureRandom.hex(4)}"
      )
    )

    assert_equal [suspended.id], VendorBusiness.suspended.pluck(:id)
  end

  test "country returns businesses operating in that country" do
    vendor = VendorBusiness.create!(@valid_attributes)

    assert_includes @country.vendor_businesses, vendor
  end

  test "registration country returns businesses registered in that country" do
    vendor = VendorBusiness.create!(@valid_attributes)

    assert_includes @registration_country.registered_vendor_businesses, vendor
  end

  test "allows businesses without a registration country" do
    vendor = VendorBusiness.create!(
      @valid_attributes.except(:registration_number, :registration_country)
                     .merge(business_type: "informal")
    )

    assert_empty @country.registered_vendor_businesses
    assert_nil vendor.registration_country
  end

  test "prevents deleting a country used by vendor businesses" do
    VendorBusiness.create!(@valid_attributes)

    assert_not @country.destroy
    assert @country.errors.any?
    assert Country.exists?(@country.id)
  end

  test "prevents deleting a country used as a vendor registration country" do
    registration_iso_code = ("AA".."ZZ").find { |code| !Country.exists?(iso_code: code) }
    registration_country = Country.create!(
      iso_code: registration_iso_code,
      name: "Registration Test Country",
      phone_calling_code: "+998",
      default_currency: @country.default_currency
    )

    vendor = VendorBusiness.create!(
      @valid_attributes.merge(registration_country: registration_country)
    )

    assert_equal @country, vendor.country
    assert_equal registration_country, vendor.registration_country

    assert_not registration_country.destroy
    assert registration_country.errors.any?
    assert Country.exists?(registration_country.id)
  end

  private

  def database_attributes
    @valid_attributes.except(:country, :registration_country).merge(
      country_id: @country.id,
      registration_country_id: @registration_country.id
    )
  end
end
