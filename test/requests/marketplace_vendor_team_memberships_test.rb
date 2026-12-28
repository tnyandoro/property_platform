require "test_helper"

class MarketplaceVendorTeamMembershipsTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: currency
    )
    @owner = create_user("owner")
    @business = VendorBusiness.create!(
      business_name: "Team Vendor #{SecureRandom.hex(3)}",
      slug: "team-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: @owner.email, contact_phone: "+27123456789", status: "pending"
    )
    @owner_membership = @business.vendor_memberships.create!(user: @owner, role: "owner")
  end

  test "lists active and revoked team memberships for an owner" do
    staff = create_user("staff")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")
    membership.update!(status: "revoked")

    get team_path, headers: bearer_headers(@owner_membership), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal %w[owner staff], data.map { |item| item.fetch("role") }.sort
    assert_equal "revoked", data.last.fetch("status")
  end

  test "owner can add an existing verified account as staff and revoke access" do
    staff = create_user("new-staff")

    post team_path, params: { email: staff.email }, headers: bearer_headers(@owner_membership), as: :json

    assert_response :created
    membership_id = response.parsed_body.dig("data", "id")
    assert_equal "staff", response.parsed_body.dig("data", "role")
    assert_equal "active", response.parsed_body.dig("data", "status")

    delete "#{team_path}/#{membership_id}", headers: bearer_headers(@owner_membership), as: :json

    assert_response :success
    assert_equal "revoked", response.parsed_body.dig("data", "status")
    assert_equal "revoked", @business.vendor_memberships.find(membership_id).status
    event = @business.vendor_team_activity_events.order(:occurred_at).last
    assert_equal "member_access_revoked", event.event_type
    assert_equal @owner.id, event.actor_id
  end


  test "owner can restore access for a previously revoked member" do
    staff = create_user("returning")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")
    membership.update!(status: "revoked")

    post team_path, params: { email: staff.email, role: "staff" },
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :created
    assert_equal membership.id, response.parsed_body.dig("data", "id")
    assert_equal "active", membership.reload.status
  end

  test "owner can promote staff to manager and demote them again" do
    staff = create_user("promote")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")

    patch "#{team_path}/#{membership.id}", params: { role: "manager" },
      headers: bearer_headers(@owner_membership), as: :json
    assert_response :success
    assert_equal "manager", membership.reload.role
    promotion = @business.vendor_team_activity_events.order(:occurred_at).last
    assert_equal "member_role_changed", promotion.event_type
    assert_equal({ "email" => staff.email, "from_role" => "staff", "to_role" => "manager" }, promotion.metadata)

    patch "#{team_path}/#{membership.id}", params: { role: "staff" },
      headers: bearer_headers(@owner_membership), as: :json
    assert_response :success
    assert_equal "staff", membership.reload.role
    assert_equal "member_role_changed", @business.vendor_team_activity_events.order(:occurred_at).last.event_type
  end

  test "manager can add staff but cannot grant manager access or change roles" do
    manager = create_user("manager")
    manager_membership = @business.vendor_memberships.create!(user: manager, role: "manager")
    staff = create_user("manager-added")

    post team_path, params: { email: staff.email, role: "staff" },
      headers: bearer_headers(manager_membership), as: :json
    assert_response :created

    other = create_user("manager-target")
    other_membership = @business.vendor_memberships.create!(user: other, role: "staff")

    post team_path, params: { email: other.email, role: "manager" },
      headers: bearer_headers(manager_membership), as: :json
    assert_response :forbidden

    patch "#{team_path}/#{other_membership.id}", params: { role: "manager" },
      headers: bearer_headers(manager_membership), as: :json
    assert_response :forbidden
  end

  test "prevents revoking the last active owner" do
    delete "#{team_path}/#{@owner_membership.id}",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :forbidden
    assert_equal "active", @owner_membership.reload.status
  end

  test "requires an existing verified account and prevents duplicate memberships" do
    unverified = User.create!(
      first_name: "Unverified", last_name: "Account",
      email: "unverified-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!"
    )

    post team_path, params: { email: unverified.email },
      headers: bearer_headers(@owner_membership), as: :json
    assert_response :unprocessable_entity

    post team_path, params: { email: @owner.email },
      headers: bearer_headers(@owner_membership), as: :json
    assert_response :unprocessable_entity
  end

  test "staff cannot view or manage the team" do
    staff = create_user("staff-view")
    staff_membership = @business.vendor_memberships.create!(user: staff, role: "staff")

    get team_path, headers: bearer_headers(staff_membership), as: :json
    assert_response :forbidden

    post team_path, params: { email: create_user("staff-invite").email },
      headers: bearer_headers(staff_membership), as: :json
    assert_response :forbidden
  end

  private

  def team_path
    "/api/v1/marketplace/vendor_businesses/#{@business.id}/team"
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
    payload = {
      token_id: SecureRandom.uuid,
      issued_at: Time.current.to_f,
      expires_at: 24.hours.from_now.to_i,
      user_id: membership.user_id,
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
