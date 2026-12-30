
require "test_helper"

class MarketplaceVendorBusinessProfilesTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: currency
    )
    @organization = Organization.create!(name: "Vendor profile #{SecureRandom.hex(3)}")
    @owner = create_user("owner")
    @manager = create_user("manager")
    @staff = create_user("staff")
    @outsider = create_user("outsider")
    @vendor = VendorBusiness.create!(
      business_name: "Profile Vendor #{SecureRandom.hex(3)}",
      slug: "profile-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country,
      contact_email: "profile-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @original_slug = @vendor.slug
    @owner_membership = @vendor.vendor_memberships.create!(user: @owner, role: "owner")
    @vendor.vendor_memberships.create!(user: @manager, role: "manager")
    @vendor.vendor_memberships.create!(user: @staff, role: "staff")
  end

  test "allows an owner to view their complete vendor profile" do
    get profile_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal @vendor.business_name, data.fetch("business_name")
    assert_equal @vendor.contact_email, data.fetch("contact_email")
    assert_equal @country.iso_code, data.dig("country", "iso_code")
  end

  test "vendor workspace credentials can manage the profile without a management workspace" do
    post "/api/v1/marketplace/vendor/login",
      params: { email: @owner.email, password: "password123" }, as: :json

    assert_response :created
    token = response.parsed_body.fetch("token")

    get profile_path, headers: bearer_headers(token), as: :json
    assert_response :success
    assert_equal @vendor.business_name, response.parsed_body.dig("data", "business_name")

    patch profile_path,
      params: { vendor_business: { description: "Vendor workspace profile update." } },
      headers: bearer_headers(token), as: :json

    assert_response :success
    assert_equal "Vendor workspace profile update.", @vendor.reload.description
  end

  test "vendor token cannot access another business through a different membership" do
    other_vendor = VendorBusiness.create!(
      business_name: "Other Profile Vendor #{SecureRandom.hex(3)}",
      slug: "other-profile-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: @country,
      contact_email: "other-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      status: "verified",
      verified_at: Time.current
    )

    other_vendor.vendor_memberships.create!(user: @owner, role: "owner")
    other_vendor.vendor_memberships.create!(user: @manager, role: "owner")

    post "/api/v1/marketplace/vendor/login",
      params: {
        email: @owner.email,
        password: "password123",
        vendor_business_id: @vendor.id
      },
      as: :json

    assert_response :created
    token = response.parsed_body.fetch("token")
    headers = bearer_headers(token)

    get profile_path, headers: headers, as: :json
    assert_response :success

    get "/api/v1/marketplace/vendor_businesses/#{other_vendor.id}/profile",
      headers: headers,
      as: :json

    assert_response :forbidden
  end

  test "allows an owner or manager to update editable profile fields" do
    patch profile_path,
      params: { vendor_business: {
        business_name: "Updated Electrical Services",
        description: "Residential and commercial electrical work.",
        contact_email: "hello@example.com",
        contact_phone: "+27119876543",
        website_url: "https://example.com"
      } },
      headers: bearer_headers(vendor_access_token(@manager)), as: :json

    assert_response :success
    @vendor.reload
    assert_equal "Updated Electrical Services", @vendor.business_name
    assert_equal "Residential and commercial electrical work.", @vendor.description
    assert_equal "hello@example.com", @vendor.contact_email
    assert_equal "+27119876543", @vendor.contact_phone
    assert_equal "https://example.com", @vendor.website_url
  end

  test "returns registration details and active registration country options" do
    get profile_path,
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")

    assert_nil data.fetch("registration_number")
    assert_nil data.fetch("registration_country")
    assert_includes data.fetch("registration_countries").map { |item| item.fetch("iso_code") },
      @country.iso_code
  end

  test "allows an owner to update and clear business registration details" do
    headers = bearer_headers(vendor_access_token(@owner))

    patch profile_path,
      params: { vendor_business: {
        registration_number: "  REG-12345  ",
        registration_country_iso_code: @country.iso_code.downcase
      } },
      headers: headers, as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal "REG-12345", data.fetch("registration_number")
    assert_equal @country.iso_code, data.dig("registration_country", "iso_code")

    patch profile_path,
      params: { vendor_business: {
        registration_number: "",
        registration_country_iso_code: ""
      } },
      headers: headers, as: :json

    assert_response :success
    assert_nil @vendor.reload.registration_number
    assert_nil @vendor.registration_country_id
  end

  test "rejects incomplete business registration details without changing the profile" do
    patch profile_path,
      params: { vendor_business: { registration_number: "REG-12345" } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :unprocessable_entity
    assert_nil @vendor.reload.registration_number
    assert_nil @vendor.registration_country_id
  end

  test "rejects an unsupported registration country" do
    patch profile_path,
      params: { vendor_business: {
        registration_number: "REG-12345",
        registration_country_iso_code: "ZZ"
      } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :unprocessable_entity
    assert_nil @vendor.reload.registration_number
    assert_nil @vendor.registration_country_id
  end

  test "allows owners to replace service categories and operating areas" do
    category = ServiceCategory.create!(
      name: "Electrical services", slug: "electrical-services-#{SecureRandom.hex(3)}",
      position: 1, active: true
    )

    patch profile_path,
      params: {
        service_category_ids: [ category.id ],
        service_areas: [
          { region: "Gauteng", city: "Johannesburg", suburb: "Fourways", coverage_radius_km: 25 },
          { region: "Gauteng", city: "Pretoria", postal_code: "0002" }
        ]
      },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal [ category.id ], data.fetch("service_categories").map { |item| item.fetch("id") }
    assert_equal 2, data.fetch("service_areas").size
    assert_equal "Johannesburg", data.fetch("service_areas").first.fetch("city")
    assert_equal @country.id, @vendor.vendor_service_areas.first.country_id
  end

  test "rejects inactive categories and invalid service areas without partial changes" do
    category = ServiceCategory.create!(
      name: "Inactive category", slug: "inactive-#{SecureRandom.hex(3)}",
      position: 1, active: false
    )

    patch profile_path,
      params: {
        vendor_business: { business_name: "Should roll back" },
        service_category_ids: [ category.id ],
        service_areas: [ { city: "Johannesburg" } ]
      },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :unprocessable_entity
    assert_not_equal "Should roll back", @vendor.reload.business_name
    assert_empty @vendor.vendor_service_categories
    assert_empty @vendor.vendor_service_areas
  end

  test "rejects an operating area without a city suburb or postal code atomically" do
    patch profile_path,
      params: {
        vendor_business: { business_name: "Should roll back" },
        service_areas: [ { region: "Gauteng" } ]
      },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :unprocessable_entity
    assert_not_equal "Should roll back", @vendor.reload.business_name
    assert_empty @vendor.vendor_service_areas
  end

  test "does not let staff change service categories or operating areas" do
    patch profile_path,
      params: {
        service_category_ids: [],
        service_areas: [ { city: "Johannesburg" } ]
      },
      headers: bearer_headers(vendor_access_token(@staff)), as: :json

    assert_response :forbidden
    assert_empty @vendor.vendor_service_areas
  end

  test "does not allow staff to view or edit private profile details" do
    headers = bearer_headers(vendor_access_token(@staff))

    get profile_path, headers: headers, as: :json
    assert_response :forbidden

    patch profile_path,
      params: { vendor_business: { business_name: "Unauthorised change" } },
      headers: headers, as: :json

    assert_response :forbidden
    assert_not_equal "Unauthorised change", @vendor.reload.business_name
  end

  test "does not allow users without a vendor membership to access the profile" do
    get profile_path, headers: bearer_headers(access_token(@outsider)), as: :json

    assert_response :forbidden
  end

  test "requires authentication" do
    get profile_path, as: :json

    assert_response :unauthorized
  end

  test "returns validation errors without changing the profile" do
    original_name = @vendor.business_name

    patch profile_path,
      params: { vendor_business: { business_name: "", contact_email: "not-an-email" } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :unprocessable_entity
    assert_equal original_name, @vendor.reload.business_name
  end

  test "does not permit changes to verification status, slug, or country" do
    patch profile_path,
      params: { vendor_business: {
        business_name: "Safe update",
        slug: "hijacked-slug",
        status: "suspended",
        country_id: unique_uuid
      } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    @vendor.reload
    assert_equal "Safe update", @vendor.business_name
    assert_equal @original_slug, @vendor.slug
    assert_equal "verified", @vendor.status
    assert_equal @country.id, @vendor.country_id
  end

  private

  def profile_path
    "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/profile"
  end

  def create_user(prefix)
    @organization.users.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize, last_name: "User", password: "password123",
      email_verified_at: Time.current, organization_role: "member"
    )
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

  def access_token(user)
    membership = user.membership_for(@organization)
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id,
        organization_id: @organization.id,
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

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end

  def unique_uuid
    SecureRandom.uuid
  end
end
