require "test_helper"

class TenantWorkflowsTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Tenant workflows #{SecureRandom.hex(4)}")
    @admin = create_user(@organization, "admin", organization_role: "administrator")
    @tenant_user = create_user(@organization, "tenant")
    @tenant_user.update!(email_verified_at: Time.current)
    @property = @organization.properties.create!(
      name: "Workflow House",
      property_type: "residential",
      address_line_1: "12 Test Road"
    )
    building = @property.buildings.create!(organization: @organization, name: "Main")
    @unit = building.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "3A",
      unit_type: "residential"
    )
    @tenant_party = @organization.parties.create!(party_type: "individual", name: "Workflow Tenant")
    account = PartyAccount.create!(
      organization: @organization,
      party: @tenant_party,
      user: @tenant_user,
      status: "verified",
      verified_by: @admin,
      verified_at: Time.current
    )
    @tenant_profile = TenantProfile.create!(organization: @organization, party_account: account)
    @lease = Lease.create!(
      organization: @organization,
      property: @property,
      unit: @unit,
      tenant: @tenant_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 5000,
      rent_currency: "ZAR"
    )
  end

  test "tenant can submit an extension request for an eligible lease" do
    post "/api/v1/tenant/leases/#{@lease.id}/extension_requests",
      params: {
        extension_request: {
          requested_end_date: (@lease.end_date + 3.months).to_s,
          message: "Please extend my tenancy."
        }
      },
      headers: tenant_headers,
      as: :json

    assert_response :created
    request = LeaseExtensionRequest.find(response.parsed_body.fetch("id"))
    assert_equal @tenant_profile.id, request.tenant_profile_id
    assert_equal @tenant_user.id, request.requested_by_id
  end

  test "tenant can accept an offered renewal and create a successor lease" do
    proposal = LeaseRenewalProposal.create!(
      organization: @organization,
      lease: @lease,
      created_by: @admin,
      proposed_start_date: @lease.end_date + 1.day,
      proposed_end_date: @lease.end_date + 1.year,
      proposed_monthly_rent: 5500,
      rent_currency: "ZAR",
      status: "offered",
      expires_at: 7.days.from_now
    )

    post "/api/v1/tenant/renewal_proposals/#{proposal.id}/accept",
      params: { renewal: { response_notes: nil } },
      headers: tenant_headers,
      as: :json

    assert_response :success
    proposal.reload
    assert_equal "accepted", proposal.status
    assert_equal @tenant_user.id, proposal.responded_by_id
    assert_equal proposal.resulting_lease_id, proposal.resulting_lease.id
  end

  test "tenant notifications can be listed and marked read" do
    notification = TenantNotification.create!(
      organization: @organization,
      tenant_profile: @tenant_profile,
      lease: @lease,
      notification_type: "lease_expiring",
      title: "Lease reminder",
      body: "Your lease is approaching renewal."
    )

    get "/api/v1/tenant/notifications", headers: tenant_headers
    assert_response :success
    assert_equal [ notification.id ], response.parsed_body.pluck("id")

    patch "/api/v1/tenant/notifications/#{notification.id}/read",
      headers: tenant_headers

    assert_response :success
    assert_not_nil notification.reload.read_at
  end

  test "tenant can only download a published property photo for their tenancy" do
    photo = PropertyPhoto.new(
      organization: @organization,
      property: @property,
      uploaded_by: @admin,
      visibility: "tenant_visible",
      published_by: @admin,
      published_at: Time.current
    )
    photo.photo.attach(
      io: StringIO.new("tenant photo"),
      filename: "property.png",
      content_type: "image/png"
    )
    photo.save!

    get "/api/v1/tenant/properties/#{@property.id}/photos/#{photo.id}/download",
      headers: tenant_headers

<<<<<<< HEAD
    assert_includes [200, 302], response.status
=======
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal "tenant photo", response.body
  end

  test "tenant evidence downloads require authentication" do
    get "/api/v1/tenant/properties/#{@property.id}/photos/#{SecureRandom.uuid}/download"

    assert_response :unauthorized
  end

  test "tenant cannot download property photos for another tenant's property" do
    other_property = @organization.properties.create!(
      name: "Other Tenant House",
      property_type: "residential"
    )
    building = other_property.buildings.create!(organization: @organization, name: "Other")
    unit = building.units.create!(
      organization: @organization,
      property: other_property,
      unit_number: "9B",
      unit_type: "residential"
    )
    other_party = @organization.parties.create!(party_type: "individual", name: "Other Tenant")
    Lease.create!(
      organization: @organization,
      property: other_property,
      unit: unit,
      tenant: other_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 5000,
      rent_currency: "ZAR"
    )
    photo = PropertyPhoto.new(
      organization: @organization,
      property: other_property,
      uploaded_by: @admin,
      visibility: "tenant_visible",
      published_by: @admin,
      published_at: Time.current
    )
    photo.photo.attach(
      io: StringIO.new("private photo"),
      filename: "private.png",
      content_type: "image/png"
    )
    photo.save!

    get "/api/v1/tenant/properties/#{other_property.id}/photos/#{photo.id}/download",
      headers: tenant_headers

    assert_response :not_found
>>>>>>> origin/feature/tenant-evidence-and-workflows
  end

  private

  def tenant_headers
    membership = @tenant_user.membership_for(@organization)
    payload = {
      token_id: SecureRandom.uuid,
      expires_at: 24.hours.from_now.to_i,
      user_id: @tenant_user.id,
      organization_id: @organization.id,
      workspace: "tenant"
    }
    payload[:membership_id] = membership.id if membership
    token = Rails.application.message_verifier(:authentication).generate(
      payload,
      purpose: :access_token,
      expires_in: 24.hours
    )
    { "Authorization" => "Bearer #{token}" }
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
end
