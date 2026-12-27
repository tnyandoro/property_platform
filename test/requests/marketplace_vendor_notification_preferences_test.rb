require "test_helper"

class MarketplaceVendorNotificationPreferencesTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: currency
    )
    @owner = create_user("owner")
    @business = VendorBusiness.create!(
      business_name: "Preferences Vendor #{SecureRandom.hex(3)}",
      slug: "preferences-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: @owner.email, contact_phone: "+27123456789", status: "pending"
    )
    @membership = @business.vendor_memberships.create!(user: @owner, role: "owner")
  end

  test "allows a team member to disable and re-enable enquiry email notifications" do
    assert @membership.email_enquiry_notifications?

    patch preferences_path, params: { email_enquiry_notifications: false },
      headers: bearer_headers(@membership), as: :json

    assert_response :success
    assert_equal false, response.parsed_body.dig("data", "email_enquiry_notifications")
    assert_not @membership.reload.email_enquiry_notifications?

    patch preferences_path, params: { email_enquiry_notifications: true },
      headers: bearer_headers(@membership), as: :json

    assert_response :success
    assert @membership.reload.email_enquiry_notifications?
  end

  test "allows a team member to disable appointment email notifications independently" do
    assert @membership.email_appointment_notifications?

    patch preferences_path, params: { email_appointment_notifications: false },
      headers: bearer_headers(@membership), as: :json

    assert_response :success
    assert_equal false, response.parsed_body.dig("data", "email_appointment_notifications")
    assert_not @membership.reload.email_appointment_notifications?
    assert @membership.email_enquiry_notifications?
  end

  test "allows a team member to disable appointment email notifications independently" do
    assert @membership.email_appointment_notifications?

    patch preferences_path, params: { email_appointment_notifications: false },
      headers: bearer_headers(@membership), as: :json

    assert_response :success
    assert_equal false, response.parsed_body.dig("data", "email_appointment_notifications")
    assert_not @membership.reload.email_appointment_notifications?
    assert @membership.email_enquiry_notifications?
  end

  test "rejects missing or non-boolean notification preferences" do
    patch preferences_path, params: {}, headers: bearer_headers(@membership), as: :json
    assert_response :unprocessable_entity

    patch preferences_path, params: { email_enquiry_notifications: "sometimes" },
      headers: bearer_headers(@membership), as: :json
    assert_response :unprocessable_entity
  end

  test "does not allow a user without active business membership to change preferences" do
    other = create_user("other")
    token_membership = @business.vendor_memberships.create!(user: other, role: "staff")
    token_membership.update!(status: "revoked")

    patch preferences_path, params: { email_enquiry_notifications: false },
      headers: bearer_headers_for(other, token_membership), as: :json

    assert_response :unauthorized
  end

  private

  def preferences_path
    "/api/v1/marketplace/vendor_businesses/#{@business.id}/notification_preferences"
  end

  def create_user(prefix)
    User.create!(
      first_name: "Vendor", last_name: prefix.titleize,
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!",
      email_verified_at: Time.current
    )
  end

  def bearer_headers(membership)
    bearer_headers_for(membership.user, membership)
  end

  def bearer_headers_for(user, membership)
    payload = {
      token_id: SecureRandom.uuid,
      issued_at: Time.current.to_f,
      expires_at: 24.hours.from_now.to_i,
      user_id: user.id,
      workspace: "vendor",
      vendor_business_id: @business.id,
      vendor_membership_id: membership.id
    }
    token = Rails.application.message_verifier(:authentication).generate(
      payload, purpose: :access_token, expires_in: 24.hours
    )
    { "Authorization" => "Bearer #{token}" }
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
