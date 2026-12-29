require "test_helper"

class MarketplaceVendorTeamInvitationsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    ActionMailer::Base.deliveries.clear
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: currency)
    @owner = create_user("owner")
    @business = VendorBusiness.create!(
      business_name: "Invitation Vendor #{SecureRandom.hex(3)}",
      slug: "invitation-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: @owner.email, contact_phone: "+27123456789", status: "pending"
    )
    @owner_membership = @business.vendor_memberships.create!(user: @owner, role: "owner")
  end

  test "owner can invite a new teammate and the email contains a secure acceptance link" do
    perform_enqueued_jobs do
      assert_difference("VendorTeamInvitation.count", 1) do
        post invitations_path, params: { email: " NEW.TEAMMATE@example.com ", role: "staff" },
          headers: bearer_headers(@owner_membership), as: :json
      end
    end

    assert_response :created
    invitation = VendorTeamInvitation.order(:created_at).last
    assert_equal "new.teammate@example.com", invitation.email
    assert_equal "pending", invitation.status
    sent_event = @business.vendor_team_activity_events.find_by!(event_type: "invitation_sent")
    assert_equal @owner.id, sent_event.actor_id
    assert_equal "VendorTeamInvitation", sent_event.subject_type
    assert_equal invitation.id, sent_event.subject_id
    assert_equal({ "email" => invitation.email, "role" => "staff" }, sent_event.metadata)
    assert_equal 1, ActionMailer::Base.deliveries.length
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ "new.teammate@example.com" ], mail.to
    assert_match(/vendor\/accept-invitation\?token=/, mail.body.encoded)
  end

  test "invitee can create an account and accept the invitation only once" do
    token = create_invitation
    payload = {
      token: token,
      user: {
        first_name: "New", last_name: "Teammate",
        password: "StrongPassword123!", password_confirmation: "StrongPassword123!"
      }
    }

    post accept_path, params: payload, as: :json
    assert_response :created
    user = User.find_by!(email: "new.teammate@example.com")
    assert user.email_verified_at.present?
    membership = @business.vendor_memberships.find_by!(user: user)
    assert_equal "staff", membership.role
    invitation = VendorTeamInvitation.find_by!(email: user.email)
    assert_equal "accepted", invitation.status
    assert_equal user, invitation.accepted_user
    accepted_event = @business.vendor_team_activity_events.find_by!(event_type: "invitation_accepted")
    assert_equal user.id, accepted_event.actor_id
    assert_equal invitation.id, accepted_event.subject_id

    post accept_path, params: payload, as: :json
    assert_response :not_found
  end

  test "managers can invite staff but cannot assign manager role" do
    manager = create_user("manager")
    membership = @business.vendor_memberships.create!(user: manager, role: "manager")

    post invitations_path, params: { email: "staff-invite@example.com", role: "staff" },
      headers: bearer_headers(membership), as: :json
    assert_response :created

    post invitations_path, params: { email: "manager-invite@example.com", role: "manager" },
      headers: bearer_headers(membership), as: :json
    assert_response :forbidden
  end

  test "existing accounts must be added through direct team access" do
    existing = create_user("existing")
    post invitations_path, params: { email: existing.email, role: "staff" },
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :conflict
    assert_empty VendorTeamInvitation.where(email: existing.email)
  end

  test "expired and revoked invitations cannot be accepted" do
    token = create_invitation
    invitation = VendorTeamInvitation.find_by!(email: "new.teammate@example.com")
    invitation.update!(expires_at: 1.minute.ago)

    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json
    assert_response :gone
    assert_equal "expired", invitation.reload.status

    token = create_invitation("revoked@example.com")
    revoked = VendorTeamInvitation.find_by!(email: "revoked@example.com")
    revoked.update!(status: "revoked", revoked_by: @owner, revoked_at: Time.current)
    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json
    assert_response :not_found
  end

  test "owner can list, resend and revoke pending invitations" do
    token = create_invitation
    invitation = VendorTeamInvitation.find_by!(email: "new.teammate@example.com")
    old_digest = invitation.token_digest

    perform_enqueued_jobs do
      post "#{invitations_path}/#{invitation.id}/resend",
        headers: bearer_headers(@owner_membership), as: :json
    end

    assert_response :success
    invitation.reload
    refute_equal old_digest, invitation.token_digest

    get invitations_path, headers: bearer_headers(@owner_membership), as: :json
    assert_response :success
    assert_equal 1, response.parsed_body.fetch("data").length

    delete "#{invitations_path}/#{invitation.id}",
      headers: bearer_headers(@owner_membership), as: :json
    assert_response :success
    assert_equal "revoked", invitation.reload.status
    revoked_event = @business.vendor_team_activity_events.find_by!(event_type: "invitation_revoked")
    assert_equal @owner.id, revoked_event.actor_id
    assert_equal invitation.id, revoked_event.subject_id
    assert_equal({ "email" => invitation.email, "role" => invitation.role }, revoked_event.metadata)

    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json
    assert_response :not_found
  end

  test "limits invitation creation per vendor business" do
    10.times do |index|
      post invitations_path,
        params: { email: "invite-#{index}@example.com", role: "staff" },
        headers: bearer_headers(@owner_membership), as: :json
      assert_response :created
    end

    post invitations_path,
      params: { email: "eleventh-invite@example.com", role: "staff" },
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :too_many_requests
    assert_equal "3600", response.headers["Retry-After"]
    assert_equal "rate_limited", response.parsed_body.fetch("code")
    assert_equal 10, @business.vendor_team_invitations.count
  end

  test "limits repeated resend requests for an invitation" do
    create_invitation
    invitation = VendorTeamInvitation.find_by!(email: "new.teammate@example.com")

    3.times do
      post "#{invitations_path}/#{invitation.id}/resend",
        headers: bearer_headers(@owner_membership), as: :json
      assert_response :success
    end

    post "#{invitations_path}/#{invitation.id}/resend",
      headers: bearer_headers(@owner_membership), as: :json
    assert_response :too_many_requests
    assert_equal "rate_limited", response.parsed_body.fetch("code")
  end

  test "invitation cannot be accepted after its inviter loses authority" do
    manager = create_user("inviting-manager")
    membership = @business.vendor_memberships.create!(user: manager, role: "manager")

    token = create_invitation("revoked-inviter@example.com", invited_by: manager)
    membership.update!(status: "revoked")

    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json

    assert_response :gone
    invitation = VendorTeamInvitation.find_by!(email: "revoked-inviter@example.com")
    assert_equal "revoked", invitation.status
    refute User.exists?(email: invitation.email)

    suspended_manager = create_user("suspended-manager")
    suspended_membership = @business.vendor_memberships.create!(user: suspended_manager, role: "manager")
    token = create_invitation("suspended-inviter@example.com", invited_by: suspended_manager)
    suspended_membership.update!(status: "suspended")

    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json

    assert_response :gone
    invitation = VendorTeamInvitation.find_by!(email: "suspended-inviter@example.com")
    assert_equal "revoked", invitation.status
    refute User.exists?(email: invitation.email)

    second_manager = create_user("demoted-manager")
    second_membership = @business.vendor_memberships.create!(user: second_manager, role: "manager")
    token = create_invitation("demoted-inviter@example.com", invited_by: second_manager)
    second_membership.update!(role: "staff")

    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json

    assert_response :gone
    invitation = VendorTeamInvitation.find_by!(email: "demoted-inviter@example.com")
    assert_equal "revoked", invitation.status
    refute User.exists?(email: invitation.email)
  end

  test "invitation cannot be accepted while the vendor business is suspended or closed" do
    token = create_invitation
    @business.update!(status: "suspended")

    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json

    assert_response :gone
    refute User.exists?(email: "new.teammate@example.com")

    @business.update!(status: "closed", verified_at: Time.current, closed_at: Time.current)
    post accept_path, params: { token: token, user: valid_user_attributes }, as: :json

    assert_response :gone
    refute User.exists?(email: "new.teammate@example.com")
  end

  private

  def invitations_path
    "/api/v1/marketplace/vendor_businesses/#{@business.id}/team_invitations"
  end

  def accept_path
    "/api/v1/marketplace/vendor/team_invitations/accept"
  end

  def create_invitation(email = "new.teammate@example.com", invited_by: @owner)
    raw_token = SecureRandom.urlsafe_base64(32)
    VendorTeamInvitation.create!(
      vendor_business: @business, invited_by: invited_by, email: email,
      role: "staff", token_digest: Digest::SHA256.hexdigest(raw_token),
      status: "pending", expires_at: 7.days.from_now
    )
    raw_token
  end

  def valid_user_attributes
    {
      first_name: "New", last_name: "Teammate",
      password: "StrongPassword123!", password_confirmation: "StrongPassword123!"
    }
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
