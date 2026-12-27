require "test_helper"

class MarketplaceVendorOnboardingTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: currency
    )
    @user = User.create!(
      first_name: "Vendor", last_name: "Owner",
      email: "vendor-onboarding-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!",
      email_verified_at: Time.current
    )
    @business = VendorBusiness.create!(
      business_name: "Onboarding Electrical #{SecureRandom.hex(3)}",
      slug: "onboarding-electrical-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: @user.email, contact_phone: "+27123456789",
      status: "pending"
    )
    @business.vendor_memberships.create!(user: @user, role: "owner")
  end

  test "returns email and business onboarding status for the authenticated vendor" do
    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json
    assert_response :created
    token = response.parsed_body.fetch("token")

    get "/api/v1/marketplace/vendor/onboarding",
      headers: { "Authorization" => "Bearer #{token}" }, as: :json

    assert_response :success, response.body
    body = response.parsed_body
    assert_equal true, body.dig("account", "email_verified")
    business = body.fetch("businesses").sole
    assert_equal @business.id, business.fetch("id")
    assert_equal "pending", business.fetch("status")
    assert_includes business.fetch("next_steps"), "Wait for the PropaKeep team to review your business"
    assert_equal 0, business.dig("readiness", "completed_steps")
    assert_equal 5, business.dig("readiness", "total_steps")
    assert_equal 0, business.dig("readiness", "percentage")
    assert_equal false, business.dig("readiness", "complete")
    assert_equal false, business.dig("profile", "service_categories_complete")
    assert_equal false, business.dig("profile", "service_areas_complete")
    assert_includes business.fetch("next_steps"), "Add your business website"
    assert_includes business.fetch("next_steps"), "Add your business registration details"
    assert_not_includes business.fetch("next_steps"), "Verify your account email"
  end


  test "reports complete profile readiness and no profile setup steps when details are present" do
    @business.update!(
      description: "Electrical installation and maintenance services.",
      website_url: "https://example.com",
      registration_number: "REG-12345",
      registration_country: @business.country
    )
    category = ServiceCategory.create!(
      name: "Electrical services", slug: "onboarding-electrical-#{SecureRandom.hex(3)}",
      position: 1, active: true
    )
    @business.service_categories << category
    @business.vendor_service_areas.create!(
      country: @business.country, city: "Johannesburg", suburb: "Fourways"
    )

    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json
    assert_response :created
    token = response.parsed_body.fetch("token")

    get "/api/v1/marketplace/vendor/onboarding",
      headers: { "Authorization" => "Bearer #{token}" }, as: :json

    assert_response :success, response.body
    business = response.parsed_body.fetch("businesses").sole
    assert_equal 5, business.dig("readiness", "completed_steps")
    assert_equal 100, business.dig("readiness", "percentage")
    assert_equal true, business.dig("readiness", "complete")
    assert_empty business.fetch("next_steps").grep(/description|website|services|service areas|registration details/i)
  end

  test "does not expose another vendor account's onboarding information" do
    other_user = User.create!(
      first_name: "Other", last_name: "Vendor",
      email: "other-onboarding-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!",
      email_verified_at: Time.current
    )
    post "/api/v1/marketplace/vendor/login",
      params: { email: other_user.email, password: "SecurePass123!" }, as: :json
    assert_response :unauthorized
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
