
require "test_helper"

class MarketplaceVendorSessionsTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: currency
    )
    organization = Organization.create!(name: "Vendor session tests #{SecureRandom.hex(3)}")
    @user = User.create!(
      legacy_organization: organization, first_name: "Vendor", last_name: "Operator",
      email: "vendor-session-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!"
    )
    @vendor = VendorBusiness.create!(
      business_name: "Session Vendor #{SecureRandom.hex(3)}",
      slug: "session-vendor-#{SecureRandom.hex(4)}", business_type: "sole_trader",
      country: country, contact_email: @user.email, contact_phone: "+27123456789",
      status: "verified", verified_at: Time.current
    )
    @membership = @vendor.vendor_memberships.create!(user: @user, role: "owner")

    backup_owner = User.create!(
      legacy_organization: organization, first_name: "Backup", last_name: "Owner",
      email: "backup-owner-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!"
    )
    @vendor.vendor_memberships.create!(user: backup_owner, role: "owner")
  end

  test "vendor sign-in issues a vendor-scoped token and opens vendor endpoints" do
    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json

    assert_response :created, response.body
    body = response.parsed_body
    assert_equal "vendor", body.dig("user", "workspace")
    assert_equal @vendor.id, body.dig("vendor_business", "id")

    get "/api/v1/marketplace/vendor_businesses/mine",
      headers: { "Authorization" => "Bearer #{body.fetch("token")}" }, as: :json

    assert_response :success, response.body
    assert_equal [ @vendor.id ],
      response.parsed_body.fetch("data").map { |item| item.fetch("id") }
  end

  test "rejects invalid credentials and users without vendor access" do
    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "incorrect-password" }, as: :json
    assert_response :unauthorized

    outsider = User.create!(
      legacy_organization: @user.legacy_organization, first_name: "No", last_name: "Vendor",
      email: "outsider-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!"
    )

    post "/api/v1/marketplace/vendor/login",
      params: { email: outsider.email, password: "SecurePass123!" }, as: :json
    assert_response :unauthorized
  end

  test "rejects suspended vendor memberships" do
    @membership.update!(status: "suspended")

    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json

    assert_response :unauthorized
  end

  test "rejects login when vendor business is suspended" do
    @vendor.update!(status: "suspended", verified_at: nil)

    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json

    assert_response :unauthorized
  end

  test "vendor token stops working after membership is revoked" do
    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json

    token = response.parsed_body.fetch("token")
    @membership.update!(status: "revoked")

    get "/api/v1/marketplace/vendor_businesses/mine",
      headers: { "Authorization" => "Bearer #{token}" }, as: :json

    assert_response :unauthorized
  end

  test "vendor token stops working after password change" do
    @user.update!(email_verified_at: Time.current)

    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json

    assert_response :created
    token = response.parsed_body.fetch("token")

    @user.update!(
      password: "AnotherSecurePass456!",
      password_confirmation: "AnotherSecurePass456!",
      password_changed_at: Time.current + 1.second
    )

    get "/api/v1/marketplace/vendor_businesses/mine",
      headers: { "Authorization" => "Bearer #{token}" }, as: :json

    assert_response :unauthorized
  end

  test "throttles repeated sign-in attempts for the same email" do
    5.times do
      post "/api/v1/marketplace/vendor/login",
        params: { email: @user.email, password: "incorrect-password" }, as: :json
      assert_response :unauthorized
    end

    post "/api/v1/marketplace/vendor/login",
      params: { email: @user.email, password: "SecurePass123!" }, as: :json

    assert_response :too_many_requests
    assert_equal "3600", response.headers["Retry-After"]
    assert_equal "rate_limited", response.parsed_body.fetch("code")
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
