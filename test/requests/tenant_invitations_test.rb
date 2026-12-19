
require "test_helper"

class TenantInvitationsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    ActionMailer::Base.deliveries.clear

    @organization = Organization.create!(
      name: "Invitations #{SecureRandom.hex(4)}"
    )

    @admin = create_user(
      @organization,
      "admin",
      organization_role: "administrator"
    )
    @admin.update!(email_verified_at: Time.current)

    @property = @organization.properties.create!(
      name: "Invitation House",
      property_type: "residential",
      address_line_1: "10 Garden Road",
      city: "Harare"
    )

    building = @property.buildings.create!(
      organization: @organization,
      name: "Main"
    )

    unit = building.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "A1",
      unit_type: "residential"
    )

    @tenant_party = @organization.parties.create!(
      party_type: "individual",
      name: "Invited Tenant"
    )

    @lease = Lease.create!(
      organization: @organization,
      property: @property,
      unit: unit,
      tenant: @tenant_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 5000,
      rent_currency: "ZAR"
    )
  end

  test "management administrator can invite a tenant and the email contains an activation link" do
    perform_enqueued_jobs do
      assert_difference("TenantInvitation.count", 1) do
        post "/api/v1/tenant_invitations",
          params: {
            tenant_invitation: {
              lease_id: @lease.id,
              email: "NEW.TENANT@example.com"
            }
          },
          headers: authenticate_as(@admin, workspace: "management"),
          as: :json
      end
    end

    assert_response :created

    invitation = TenantInvitation.order(:created_at).last

    assert_equal "new.tenant@example.com", invitation.target_email
    assert_equal "pending", invitation.status
    assert_equal 1, ActionMailer::Base.deliveries.length

    mail = ActionMailer::Base.deliveries.last

    assert_equal [ "new.tenant@example.com" ], mail.to
    assert_includes mail.from.join, "estate360@saraphim.co.za"
    assert_match(
      /accept-tenant-invitation\?token=/,
      mail.body.encoded
    )
  end

  test "tenant can preview and accept an invitation then sign in" do
    token = create_invitation_token

    get "/api/v1/tenant/invitations/#{token}"

    assert_response :success
    assert_equal "new.tenant@example.com", response.parsed_body.fetch("email")
    assert_equal "Invitation House", response.parsed_body.fetch("property")

    post "/api/v1/tenant/invitations/#{token}/accept",
      params: {
        user: {
          first_name: "New",
          last_name: "Tenant",
          password: "StrongPassword123!",
          password_confirmation: "StrongPassword123!"
        }
      },
      as: :json

    assert_response :created

    user = User.find_by!(email: "new.tenant@example.com")

    assert user.email_verified_at.present?
    assert user.tenant_profiles.exists?(organization_id: @organization.id)

    assert_equal(
      "accepted",
      TenantInvitation.find_by!(target_email: user.email).status
    )

    post "/api/v1/login",
      params: {
        email: user.email,
        password: "StrongPassword123!",
        workspace: "tenant",
        organization_id: @organization.id
      },
      as: :json

    assert_response :created
    assert_equal "tenant", response.parsed_body.dig("user", "workspace")
  end

  test "an invitation cannot be accepted twice" do
    token = create_invitation_token

    payload = {
      user: {
        first_name: "New",
        last_name: "Tenant",
        password: "StrongPassword123!",
        password_confirmation: "StrongPassword123!"
      }
    }

    post "/api/v1/tenant/invitations/#{token}/accept",
      params: payload,
      as: :json

    assert_response :created

    post "/api/v1/tenant/invitations/#{token}/accept",
      params: payload,
      as: :json

    assert_response :not_found
  end

  test "members without property invitation authority cannot create tenant invitations" do
    tenant_user = create_user(@organization, "tenant")

    post "/api/v1/tenant_invitations",
      params: {
        tenant_invitation: {
          lease_id: @lease.id,
          email: "new.tenant@example.com"
        }
      },
      headers: authenticate_as(tenant_user, workspace: "management"),
      as: :json

    assert_response :forbidden
  end

  test "management users can list invitations for an authorised property" do
    create_invitation_token

    get "/api/v1/tenant_invitations",
      params: { property_id: @property.id },
      headers: authenticate_as(@admin, workspace: "management").merge(
        "Accept" => "application/json"
      )

    assert_response :success

    invitations = response.parsed_body.fetch("invitations")

    assert_equal 1, invitations.length
    assert_equal "new.tenant@example.com", invitations.first.fetch("email")
    assert_equal "pending", invitations.first.fetch("status")
  end

  test "creating a new invitation expires an old pending invitation first" do
    create_invitation_token

    old_invitation = TenantInvitation.find_by!(
      target_email: "new.tenant@example.com"
    )

    old_invitation.update!(expires_at: 1.minute.ago)

    assert_difference("TenantInvitation.count", 1) do
      post "/api/v1/tenant_invitations",
        params: {
          tenant_invitation: {
            lease_id: @lease.id,
            email: "new.tenant@example.com"
          }
        },
        headers: authenticate_as(@admin, workspace: "management"),
        as: :json
    end

    assert_response :created
    assert_equal "expired", old_invitation.reload.status
    assert_equal "pending", TenantInvitation.order(:created_at).last.status
  end

  test "resending a pending invitation rotates its token and extends expiry" do
    old_token = create_invitation_token

    invitation = TenantInvitation.find_by!(
      token_digest: Digest::SHA256.hexdigest(old_token)
    )

    old_digest = invitation.token_digest
    old_expiry = invitation.expires_at

    perform_enqueued_jobs do
      post "/api/v1/tenant_invitations/#{invitation.id}/resend",
        headers: authenticate_as(@admin, workspace: "management"),
        as: :json
    end

    assert_response :success

    invitation.reload

    assert_not_equal old_digest, invitation.token_digest
    assert_operator invitation.expires_at, :>, old_expiry
    assert_equal 1, ActionMailer::Base.deliveries.length

    new_token = ActionMailer::Base.deliveries.last.body.encoded[
      /token=([A-Za-z0-9_-]+)/, 1
    ]

    assert new_token.present?

    get "/api/v1/tenant/invitations/#{old_token}"
    assert_response :not_found

    get "/api/v1/tenant/invitations/#{new_token}"
    assert_response :success
  end

  test "invitation email idempotency key is stable per token and changes after rotation" do
    token = create_invitation_token
    invitation = TenantInvitation.find_by!(
      token_digest: Digest::SHA256.hexdigest(token)
    )

    first_key = TenantInvitationMailer.invitation(invitation, token)
      .message["X-Resend-Idempotency-Key"].value
    repeated_key = TenantInvitationMailer.invitation(invitation, token)
      .message["X-Resend-Idempotency-Key"].value

    assert_equal first_key, repeated_key

    replacement_token = SecureRandom.urlsafe_base64(32)
    invitation.update!(token_digest: Digest::SHA256.hexdigest(replacement_token))

    replacement_key = TenantInvitationMailer.invitation(invitation, replacement_token)
      .message["X-Resend-Idempotency-Key"].value

    refute_equal first_key, replacement_key
    assert_operator replacement_key.length, :<=, 256
  end

  test "queued invitation delivery ignores a token replaced by a resend" do
    old_token = create_invitation_token
    invitation = TenantInvitation.find_by!(
      token_digest: Digest::SHA256.hexdigest(old_token)
    )
    new_token = SecureRandom.urlsafe_base64(32)
    invitation.update!(token_digest: Digest::SHA256.hexdigest(new_token))

    DeliverTenantInvitationJob.perform_now(
      invitation.id,
      TenantInvitationTokenEncryptor.encrypt(old_token)
    )

    assert_empty ActionMailer::Base.deliveries
  end

  test "queued invitation delivery ignores a revoked invitation" do
    token = create_invitation_token
    invitation = TenantInvitation.find_by!(
      token_digest: Digest::SHA256.hexdigest(token)
    )
    invitation.update!(
      status: "revoked",
      revoked_by: @admin,
      revoked_at: Time.current
    )

    DeliverTenantInvitationJob.perform_now(
      invitation.id,
      TenantInvitationTokenEncryptor.encrypt(token)
    )

    assert_empty ActionMailer::Base.deliveries
  end

  test "queued invitation delivery safely discards a deleted invitation" do
    token = create_invitation_token
    invitation = TenantInvitation.find_by!(
      token_digest: Digest::SHA256.hexdigest(token)
    )
    invitation_id = invitation.id
    invitation.destroy!

    assert_nothing_raised do
      DeliverTenantInvitationJob.perform_now(
        invitation_id,
        TenantInvitationTokenEncryptor.encrypt(token)
      )
    end

    assert_empty ActionMailer::Base.deliveries
  end

  test "queued invitation delivery rejects a tampered encrypted token" do
    token = create_invitation_token
    invitation = TenantInvitation.find_by!(
      token_digest: Digest::SHA256.hexdigest(token)
    )
    encrypted_token = TenantInvitationTokenEncryptor.encrypt(token)

    assert_raises(ActiveSupport::MessageEncryptor::InvalidMessage) do
      DeliverTenantInvitationJob.perform_now(invitation.id, "#{encrypted_token}tampered")
    end

    assert_empty ActionMailer::Base.deliveries
  end

  test "revoking an invitation immediately invalidates its activation link" do
    token = create_invitation_token

    invitation = TenantInvitation.find_by!(
      token_digest: Digest::SHA256.hexdigest(token)
    )

    post "/api/v1/tenant_invitations/#{invitation.id}/revoke",
      headers: authenticate_as(@admin, workspace: "management"),
      as: :json

    assert_response :success

    assert_equal "revoked", invitation.reload.status
    assert invitation.revoked_at.present?
    assert_equal @admin, invitation.revoked_by

    get "/api/v1/tenant/invitations/#{token}"
    assert_response :not_found
  end


  test "management users cannot resend or revoke another organisation's invitation" do
    other_organization = Organization.create!(name: "Other invitations #{SecureRandom.hex(4)}")
    other_admin = create_user(other_organization, "other-admin", organization_role: "administrator")
    other_property = other_organization.properties.create!(
      name: "Other Invitation House",
      property_type: "residential",
      address_line_1: "99 Other Road"
    )
    other_building = other_property.buildings.create!(
      organization: other_organization,
      name: "Other Main"
    )
    other_unit = other_building.units.create!(
      organization: other_organization,
      property: other_property,
      unit_number: "B1",
      unit_type: "residential"
    )
    other_party = other_organization.parties.create!(
      party_type: "individual",
      name: "Other Invited Tenant"
    )
    other_lease = Lease.create!(
      organization: other_organization,
      property: other_property,
      unit: other_unit,
      tenant: other_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 5000,
      rent_currency: "ZAR"
    )
    other_invitation = TenantInvitation.create!(
      organization: other_organization,
      tenant_party: other_party,
      property: other_property,
      lease: other_lease,
      invited_by: other_admin,
      target_email: "foreign-tenant@example.com",
      token_digest: Digest::SHA256.hexdigest(SecureRandom.urlsafe_base64(32)),
      expires_at: 7.days.from_now
    )
    headers = authenticate_as(@admin, workspace: "management")

    get "/api/v1/tenant_invitations",
      params: { property_id: other_property.id },
      headers: headers
    assert_response :success
    assert_empty response.parsed_body.fetch("invitations")

    post "/api/v1/tenant_invitations",
      params: {
        tenant_invitation: {
          lease_id: other_lease.id,
          email: "attempted-foreign-tenant@example.com"
        }
      },
      headers: headers,
      as: :json
    assert_response :not_found

    post "/api/v1/tenant_invitations/#{other_invitation.id}/resend",
      headers: headers,
      as: :json
    assert_response :not_found

    post "/api/v1/tenant_invitations/#{other_invitation.id}/revoke",
      headers: headers,
      as: :json
    assert_response :not_found

    assert_equal "pending", other_invitation.reload.status
  end

  test "users without property invitation authority cannot resend or revoke invitations" do
    create_invitation_token
    invitation = TenantInvitation.find_by!(target_email: "new.tenant@example.com")
    member = create_user(@organization, "unauthorised-member")

    headers = authenticate_as(member, workspace: "management")
    post "/api/v1/tenant_invitations/#{invitation.id}/resend",
      headers: headers,
      as: :json
    assert_response :forbidden

    post "/api/v1/tenant_invitations/#{invitation.id}/revoke",
      headers: headers,
      as: :json
    assert_response :forbidden

    assert_equal "pending", invitation.reload.status
  end

  private

  def create_invitation_token
    token = SecureRandom.urlsafe_base64(32)

    TenantInvitation.create!(
      organization: @organization,
      tenant_party: @tenant_party,
      property: @property,
      lease: @lease,
      invited_by: @admin,
      target_email: "new.tenant@example.com",
      token_digest: Digest::SHA256.hexdigest(token),
      expires_at: 7.days.from_now
    )

    token
  end

  def create_user(organization, prefix, organization_role: "member")
    organization.users.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: "Test",
      last_name: "User",
      password: "password123",
      organization_role: organization_role
    )
  end

  def authenticate_as(user, workspace:)
    membership = user.membership_for(@organization)

    payload = {
      token_id: SecureRandom.uuid,
      expires_at: 24.hours.from_now.to_i,
      user_id: user.id,
      organization_id: @organization.id,
      workspace: workspace
    }

    payload[:membership_id] = membership.id if workspace == "management" && membership

    token = Rails.application.message_verifier(:authentication).generate(
      payload,
      purpose: :access_token,
      expires_in: 24.hours
    )

    { "Authorization" => "Bearer #{token}" }
  end
end
