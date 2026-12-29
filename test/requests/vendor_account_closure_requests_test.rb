require "test_helper"

class VendorAccountClosureRequestsTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Test Country",
      phone_calling_code: "+999", default_currency: @currency
    )
    @organization = Organization.create!(name: "Closure tests #{SecureRandom.hex(3)}")
    @owner = create_user("owner")
    @manager = create_user("manager")
    @admin = create_user("admin")
    @vendor = VendorBusiness.create!(
      business_name: "Closure Vendor #{SecureRandom.hex(3)}",
      slug: "closure-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "closure-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      status: "verified",
      verified_at: Time.current
    )
    @owner_membership = @vendor.vendor_memberships.create!(user: @owner, role: "owner")
    @vendor.vendor_memberships.create!(user: @manager, role: "manager")
    PlatformAdministratorGrant.create!(
      user: @admin, granted_by: @admin, reason: "Integration test platform administrator"
    )
  end

  test "active owner can request closure without disabling the business" do
    post vendor_closure_path,
      params: { reason: "We are winding down this vendor business." },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :created
    assert_equal "pending", response.parsed_body.dig("data", "status")
    assert_equal "verified", @vendor.reload.status
    assert_nil @vendor.closed_at
  end

  test "manager cannot request closure" do
    post vendor_closure_path,
      params: { reason: "We are winding down this vendor business." },
      headers: bearer_headers(vendor_access_token(@manager)), as: :json

    assert_response :forbidden
    assert_empty @vendor.vendor_account_closure_requests
  end

  test "rejects a second pending request" do
    @vendor.vendor_account_closure_requests.create!(
      requested_by: @owner, reason: "We are winding down this business."
    )

    post vendor_closure_path,
      params: { reason: "We want to close this vendor account." },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :conflict
    assert_equal 1, @vendor.vendor_account_closure_requests.pending.count
  end

  test "requester can withdraw a pending closure request" do
    request = @vendor.vendor_account_closure_requests.create!(
      requested_by: @owner, reason: "We are winding down this business."
    )

    post "#{vendor_closure_path}/#{request.id}/withdraw",
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    assert_equal "withdrawn", request.reload.status
    assert_equal @owner.id, request.withdrawn_by_id
    assert_equal "verified", @vendor.reload.status
  end

  test "platform administrator sees pending requests" do
    @vendor.vendor_account_closure_requests.create!(
      requested_by: @owner, reason: "We are winding down this business."
    )

    get platform_requests_path, headers: bearer_headers(management_access_token(@admin)), as: :json

    assert_response :success
    assert_equal 1, response.parsed_body.fetch("data").size
  end

  test "non platform administrator cannot review closure requests" do
    get platform_requests_path, headers: bearer_headers(management_access_token(@manager)), as: :json

    assert_response :forbidden
  end

  test "approval is blocked by outstanding enquiries" do
    request = @vendor.vendor_account_closure_requests.create!(
      requested_by: @owner, reason: "We are winding down this business."
    )
    @vendor.vendor_enquiries.create!(
      contact_name: "Customer", contact_email: "customer@example.com",
      contact_phone: "+27123456789", subject: "Repair request",
      message: "Please repair the electrical installation.", status: "new"
    )

    post "#{platform_requests_path}/#{request.id}/approve",
      headers: bearer_headers(management_access_token(@admin)), as: :json

    assert_response :unprocessable_entity
    assert_equal "closure_blocked", response.parsed_body.fetch("code")
    assert_equal "verified", @vendor.reload.status
    assert_equal "pending", request.reload.status
  end

  test "approval is blocked by unresolved relationships and unexpired invitations" do
    @vendor.organization_vendor_relationships.create!(
      organization: @organization, created_by: @owner, status: "pending"
    )
    @vendor.vendor_team_invitations.create!(
      email: "invite-#{SecureRandom.hex(3)}@example.com",
      token_digest: Digest::SHA256.hexdigest(SecureRandom.hex(16)),
      role: "manager", invited_by: @owner, expires_at: 1.day.from_now
    )
    request = @vendor.vendor_account_closure_requests.create!(
      requested_by: @owner, reason: "We are winding down this business."
    )

    post "#{platform_requests_path}/#{request.id}/approve",
      headers: bearer_headers(management_access_token(@admin)), as: :json

    assert_response :unprocessable_entity
    codes = response.parsed_body.fetch("blockers").map { |blocker| blocker.fetch("code") }
    assert_includes codes, "unresolved_organization_relationships"
    assert_includes codes, "unexpired_team_invitations"
    assert_equal "verified", @vendor.reload.status
  end

  test "platform administrator can approve closure when obligations are resolved" do
    request = @vendor.vendor_account_closure_requests.create!(
      requested_by: @owner, reason: "We are winding down this business."
    )

    post "#{platform_requests_path}/#{request.id}/approve",
      params: { review_notes: "Obligations checked and closure approved." },
      headers: bearer_headers(management_access_token(@admin)), as: :json

    assert_response :success
    assert_equal "closed", @vendor.reload.status
    assert_not_nil @vendor.closed_at
    assert_equal "approved", request.reload.status
    assert_equal @admin.id, request.reviewed_by_id
    assert_not_nil @vendor.verified_at
  end

  test "platform administrator must explain a rejection" do
    request = @vendor.vendor_account_closure_requests.create!(
      requested_by: @owner, reason: "We are winding down this business."
    )

    post "#{platform_requests_path}/#{request.id}/reject",
      params: { review_notes: "Insufficient supporting information." },
      headers: bearer_headers(management_access_token(@admin)), as: :json

    assert_response :success
    assert_equal "rejected", request.reload.status
    assert_equal "Insufficient supporting information.", request.review_notes
    assert_equal "verified", @vendor.reload.status
  end

  test "closed vendor cannot sign in to its workspace" do
    @vendor.update!(status: "closed", closed_at: Time.current)

    post "/api/v1/marketplace/vendor/login",
      params: { email: @owner.email, password: "password123" }, as: :json

    assert_response :unauthorized
  end

  test "closed vendor cannot create new team invitations" do
    @vendor.update!(status: "closed", closed_at: Time.current)

    invitation = @vendor.vendor_team_invitations.new(
      email: "new-#{SecureRandom.hex(3)}@example.com",
      token_digest: Digest::SHA256.hexdigest(SecureRandom.hex(16)),
      role: "manager", invited_by: @owner, expires_at: 1.day.from_now
    )

    assert_not invitation.save
    assert_includes invitation.errors[:vendor_business], "is closed and cannot accept new activity"
  end

  private

  def vendor_closure_path
    "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/closure_request"
  end

  def platform_requests_path
    "/api/v1/platform/vendor_account_closure_requests"
  end

  def create_user(prefix)
    @organization.users.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize,
      last_name: "User",
      password: "password123",
      email_verified_at: Time.current,
      organization_role: "member"
    )
  end

  def vendor_access_token(user)
    membership = @vendor.vendor_memberships.find_by!(user: user)
    token_for(
      user,
      workspace: "vendor",
      vendor_business_id: @vendor.id,
      vendor_membership_id: membership.id
    )
  end

  def management_access_token(user)
    membership = user.membership_for(@organization)
    token_for(
      user,
      workspace: "management",
      organization_id: @organization.id,
      membership_id: membership.id
    )
  end

  def token_for(user, **payload)
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id
      }.merge(payload),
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
end
