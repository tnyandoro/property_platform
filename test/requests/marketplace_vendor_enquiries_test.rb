require "test_helper"

class MarketplaceVendorEnquiriesTest < ActionDispatch::IntegrationTest
  setup do
    @original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new

    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2),
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )
    @category = ServiceCategory.create!(
      name: "Electrical #{SecureRandom.hex(3)}",
      slug: "electrical-#{SecureRandom.hex(4)}",
      position: 1
    )
    @vendor = VendorBusiness.create!(
      business_name: "Verified Vendor #{SecureRandom.hex(3)}",
      slug: "verified-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      status: "verified",
      verified_at: Time.current
    )
    @vendor.vendor_service_categories.create!(service_category: @category)
    Rails.cache.clear
  end

  test "allows a public visitor to submit an enquiry without an account" do
    post "/api/v1/marketplace/vendors/#{@vendor.slug}/enquiries",
      params: { enquiry: valid_enquiry },
      as: :json

    assert_response :created, "Unexpected response: #{response.status} #{response.body}"
    data = response.parsed_body.fetch("data")
    assert_equal "new", data.fetch("status")
    assert_equal @vendor.id, data.fetch("vendor_business_id")
    assert_not data.key?("contact")
    assert_equal 1, @vendor.vendor_enquiries.count
    assert_nil @vendor.vendor_enquiries.sole.user
  end

  test "rejects invalid public enquiry data" do
    post "/api/v1/marketplace/vendors/#{@vendor.slug}/enquiries",
      params: { enquiry: valid_enquiry.merge(contact_email: "not-an-email") },
      as: :json

    assert_response :unprocessable_entity
    assert_equal 0, @vendor.vendor_enquiries.count
  end

  test "rate limits repeated public enquiries from the same IP for the same vendor" do
    5.times do
      post "/api/v1/marketplace/vendors/#{@vendor.slug}/enquiries",
        params: { enquiry: valid_enquiry },
        as: :json
      assert_response :created
    end

    post "/api/v1/marketplace/vendors/#{@vendor.slug}/enquiries",
      params: { enquiry: valid_enquiry },
      as: :json

    assert_response :too_many_requests
    assert_equal 5, @vendor.vendor_enquiries.count
  end

  teardown do
    Rails.cache = @original_cache if @original_cache
  end

  private

  def valid_enquiry
    {
      service_category_id: @category.id,
      contact_name: "Alex Customer",
      contact_email: "alex@example.com",
      contact_phone: "+27111222333",
      subject: "Electrical inspection request",
      message: "Please contact me to arrange an electrical inspection."
    }
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
