require "test_helper"

class MarketplaceCustomerSavedVendorsTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Saved Vendor Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Saved Vendor Country",
      phone_calling_code: "+999", default_currency: currency
    )
    @organization = Organization.create!(name: "Saved vendor customer #{SecureRandom.hex(3)}")
    @customer = create_user(@organization, "customer")
    @vendor = create_vendor(country, "Saved Electrician")
  end

  test "requires authentication to list saved vendors" do
    get "/api/v1/marketplace/customer/saved_vendors", as: :json
    assert_response :unauthorized
  end

  test "customer can save a verified vendor and retrieve its public summary" do
    post "/api/v1/marketplace/customer/saved_vendors",
      params: { vendor_business_id: @vendor.id },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :created
    assert_equal @vendor.id, response.parsed_body.dig("data", "id")
    assert_equal @vendor.business_name, response.parsed_body.dig("data", "name")

    get "/api/v1/marketplace/customer/saved_vendors",
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success
    assert_equal [@vendor.id], response.parsed_body.fetch("data").map { |item| item.fetch("id") }
  end

  test "saving the same vendor twice is idempotent" do
    2.times do |index|
      post "/api/v1/marketplace/customer/saved_vendors",
        params: { vendor_business_id: @vendor.id },
        headers: bearer_headers(access_token(@customer)), as: :json
      assert_equal(index.zero? ? 201 : 200, response.status)
    end

    assert_equal 1, @customer.customer_saved_vendors.count
  end

  test "does not allow saving pending or suspended vendors" do
    pending = create_vendor(@vendor.country, "Pending Vendor", status: "pending")
    post "/api/v1/marketplace/customer/saved_vendors",
      params: { vendor_business_id: pending.id },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :not_found
  end

  test "customer can only remove their own saved vendors" do
    other_organization = Organization.create!(name: "Other saved vendor customer #{SecureRandom.hex(3)}")
    other = create_user(other_organization, "other")
    @customer.customer_saved_vendors.create!(vendor_business: @vendor)

    delete "/api/v1/marketplace/customer/saved_vendors/#{@vendor.id}",
      headers: bearer_headers(access_token(other)), as: :json
    assert_response :not_found

    delete "/api/v1/marketplace/customer/saved_vendors/#{@vendor.id}",
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :no_content
    assert_empty @customer.customer_saved_vendors.reload
  end

  private

  def create_vendor(country, name, status: "verified")
    VendorBusiness.create!(
      business_name: "#{name} #{SecureRandom.hex(3)}",
      slug: "#{name.parameterize}-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: "#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789", status: status,
      verified_at: status == "verified" ? Time.current : nil
    )
  end

  def create_user(organization, prefix)
    user = User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize, last_name: "Customer",
      password: "password123", email_verified_at: Time.current,
      skip_initial_organization_membership: true
    )
    organization.organization_memberships.create!(user: user, role: "member", status: "active")
    user
  end

  def access_token(user)
    membership = user.organization_memberships.active.first
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid, issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i, user_id: user.id,
        organization_id: membership&.organization_id, membership_id: membership&.id,
        workspace: "management"
      },
      purpose: :access_token, expires_in: 24.hours
    )
  end

  def bearer_headers(token)
    { "Authorization" => "Bearer #{token}" }
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
