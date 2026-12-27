require "test_helper"

class MarketplaceVendorTeamActivityTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: currency)
    @owner = create_user("owner")
    @business = VendorBusiness.create!(
      business_name: "Activity Vendor #{SecureRandom.hex(3)}",
      slug: "activity-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: @owner.email, contact_phone: "+27123456789", status: "pending"
    )
    @owner_membership = @business.vendor_memberships.create!(user: @owner, role: "owner")
  end

  test "owner can view recent team activity" do
    staff = create_user("staff")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")
    event = VendorTeamActivityEvent.record!(
      vendor_business: @business, actor: @owner, event_type: "member_added",
      subject: membership, metadata: { "email" => staff.email, "role" => "staff" }
    )

    get activity_path, headers: bearer_headers(@owner_membership), as: :json

    assert_response :success
    item = response.parsed_body.fetch("data").first
    assert_equal event.id, item.fetch("id")
    assert_equal "member_added", item.fetch("event_type")
    assert_equal "Owner Account", item.fetch("actor_name")
  end

  test "staff cannot view team activity" do
    staff = create_user("staff-reader")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")

    get activity_path, headers: bearer_headers(membership), as: :json

    assert_response :forbidden
  end

  private

  def activity_path
    "/api/v1/marketplace/vendor_businesses/#{@business.id}/team_activity"
  end

  def create_user(prefix)
    User.create!(
      first_name: prefix.titleize, last_name: "Account",
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!",
      email_verified_at: Time.current
    )
  end

  def bearer_headers(membership)
    payload = {
      token_id: SecureRandom.uuid, issued_at: Time.current.to_f,
      expires_at: 24.hours.from_now.to_i, user_id: membership.user_id,
      workspace: "vendor", vendor_business_id: @business.id,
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
