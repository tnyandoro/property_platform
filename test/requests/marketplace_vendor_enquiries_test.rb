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
    @owner = create_user("owner")
    @manager = create_user("manager")
    @staff = create_user("staff")
    @outsider = create_user("outsider")

    @owner_membership = @vendor.vendor_memberships.create!(user: @owner, role: "owner")
    @vendor.vendor_memberships.create!(user: @manager, role: "manager")
    @vendor.vendor_memberships.create!(user: @staff, role: "staff")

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

  test "owner can list vendor enquiries including contact details" do
    enquiry = create_enquiry

    get enquiries_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data").sole
    assert_equal enquiry.id, data.fetch("id")
    assert_equal "Alex Customer", data.dig("contact", "name")
    assert_equal "alex@example.com", data.dig("contact", "email")
  end

  test "owner can update an enquiry status" do
    enquiry = create_enquiry

    patch enquiry_path(enquiry), params: { status: "in_progress" },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    assert_equal "in_progress", enquiry.reload.status
  end

  test "staff can list enquiries but cannot update them" do
    enquiry = create_enquiry
    headers = bearer_headers(vendor_access_token(@staff))

    get enquiries_path, headers: headers, as: :json
    assert_response :success

    patch enquiry_path(enquiry), params: { status: "in_progress" },
      headers: headers, as: :json

    assert_response :forbidden
    assert_equal "new", enquiry.reload.status
  end

  test "vendor token cannot access another vendor enquiries" do
    other_vendor = VendorBusiness.create!(
      business_name: "Other Vendor #{SecureRandom.hex(3)}",
      slug: "other-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @vendor.country,
      contact_email: "other-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    other_vendor.vendor_memberships.create!(user: @owner, role: "owner")

    get "/api/v1/marketplace/vendor_businesses/#{other_vendor.id}/enquiries",
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :forbidden
  end

  test "management workspace token cannot access vendor enquiries" do
    get enquiries_path, headers: bearer_headers(management_access_token(@owner)), as: :json

    assert_response :forbidden
  end

  test "vendor enquiry listing requires authentication" do
    get enquiries_path, as: :json

    assert_response :unauthorized
  end

  teardown do
    Rails.cache = @original_cache if @original_cache
  end

  private

  def create_user(prefix)
    organization = Organization.create!(name: "Enquiry #{prefix} #{SecureRandom.hex(3)}")
    organization.users.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize, last_name: "User",
      password: "password123", email_verified_at: Time.current,
      organization_role: "member"
    )
  end

  def create_enquiry
    @vendor.vendor_enquiries.create!(
      service_category: @category,
      contact_name: "Alex Customer",
      contact_email: "alex@example.com",
      contact_phone: "+27111222333",
      subject: "Electrical inspection request",
      message: "Please contact me.",
      status: "new",
      source: "marketplace"
    )
  end

  def enquiries_path
    "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/enquiries"
  end

  def enquiry_path(enquiry)
    "#{enquiries_path}/#{enquiry.id}"
  end

  def vendor_access_token(user)
    membership = @vendor.vendor_memberships.find_by!(user: user)
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id,
        workspace: "vendor",
        vendor_business_id: @vendor.id,
        vendor_membership_id: membership.id
      },
      purpose: :access_token,
      expires_in: 24.hours
    )
  end

  def management_access_token(user)
    organization = user.legacy_organization
    membership = user.membership_for(organization)
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id,
        organization_id: organization.id,
        membership_id: membership.id,
        workspace: "management"
      },
      purpose: :access_token,
      expires_in: 24.hours
    )
  end

  def bearer_headers(token)
    { "Authorization" => "Bearer #{token}" }
  end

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
