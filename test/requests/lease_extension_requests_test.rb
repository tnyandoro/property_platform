require "test_helper"

class LeaseExtensionRequestsTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Extension workflow #{SecureRandom.hex(4)}")
    @admin = @organization.users.create!(
      email: "extension.admin.#{SecureRandom.hex(4)}@example.com",
      first_name: "Alex",
      last_name: "Admin",
      password: "password123",
      organization_role: "administrator"
    )
    @tenant_user = @organization.users.create!(
      email: "extension.tenant.#{SecureRandom.hex(4)}@example.com",
      first_name: "Taylor",
      last_name: "Tenant",
      password: "password123"
    )
    @property = @organization.properties.create!(name: "Extension Property", property_type: "residential")
    building = @property.buildings.create!(organization: @organization, name: "Main")
    unit = building.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "1",
      unit_type: "residential"
    )
    @tenant_party = @organization.parties.create!(party_type: "individual", name: "Taylor Tenant")
    account = PartyAccount.create!(
      organization: @organization,
      user: @tenant_user,
      party: @tenant_party,
      status: "verified",
      verified_by: @admin,
      verified_at: Time.current
    )
    @tenant_profile = TenantProfile.create!(organization: @organization, party_account: account)
    @lease = Lease.create!(
      organization: @organization,
      property: @property,
      unit: unit,
      tenant: @tenant_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: 1.year.ago.to_date,
      end_date: 2.months.from_now.to_date,
      monthly_rent: 5000,
      rent_currency: "ZAR"
    )
    authenticate_as(@admin)
  end

  test "property managers can list extension requests for a lease" do
    request = create_extension_request

    get extension_requests_path, headers: @auth_headers

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 1, payload.length
    assert_equal request.id, payload.first.fetch("id")
    assert_equal "Taylor Tenant", payload.first.fetch("tenant_name")
    assert_equal "pending", payload.first.fetch("status")
  end

  test "property managers can decline a pending extension request" do
    request = create_extension_request

    post "#{extension_requests_path}/#{request.id}/reject",
      params: { response_notes: "The requested period is unavailable." },
      headers: @auth_headers,
      as: :json

    assert_response :success
    request.reload
    assert_equal "rejected", request.status
    assert_equal @admin, request.responded_by
    assert_not_nil request.responded_at
    assert_equal "The requested period is unavailable.", request.response_notes
    notification = TenantNotification.find_by!(lease_extension_request: request)
    assert_equal @tenant_profile, notification.tenant_profile
  end

  test "property managers can respond to an extension request with a renewal proposal" do
    request = create_extension_request
    proposed_start = @lease.end_date + 1
    proposed_end = proposed_start + 1.year

    assert_difference "LeaseRenewalProposal.count", 1 do
      assert_difference "TenantNotification.count", 1 do
        post "#{extension_requests_path}/#{request.id}/create_proposal",
          params: {
            renewal_proposal: {
              proposed_start_date: proposed_start.iso8601,
              proposed_end_date: proposed_end.iso8601,
              proposed_monthly_rent: "5500",
              rent_currency: "ZAR",
              proposed_terms: "Renewed for another year.",
              expires_at: 10.days.from_now.iso8601
            },
            response_notes: "A renewal offer is ready."
          },
          headers: @auth_headers,
          as: :json
      end
    end

    assert_response :created
    request.reload
    assert_equal "proposal_created", request.status
    assert_equal @admin, request.responded_by
    proposal = request.lease_renewal_proposal
    assert_equal "offered", proposal.status
    assert_equal proposed_start, proposal.proposed_start_date
    assert_equal proposed_end, proposal.proposed_end_date
    assert_equal BigDecimal("5500"), proposal.proposed_monthly_rent
    notification = TenantNotification.find_by!(lease_renewal_proposal: proposal)
    assert_equal @tenant_profile, notification.tenant_profile
  end

  test "a reviewed extension request cannot be changed again" do
    request = create_extension_request
    request.update!(
      status: "rejected",
      responded_by: @admin,
      responded_at: Time.current
    )

    post "#{extension_requests_path}/#{request.id}/reject",
      headers: @auth_headers,
      as: :json

    assert_response :conflict
  end

  private

  def create_extension_request
    LeaseExtensionRequest.create!(
      organization: @organization,
      lease: @lease,
      tenant_profile: @tenant_profile,
      requested_by: @tenant_user,
      requested_end_date: @lease.end_date + 3.months,
      message: "I would like to extend my tenancy."
    )
  end

  def extension_requests_path
    "/api/v1/properties/#{@property.id}/leases/#{@lease.id}/extension_requests"
  end

  def authenticate_as(user)
    user.update!(email_verified_at: Time.current) if user.email_verified_at.nil?
    post api_v1_login_path,
      params: { email: user.email, password: "password123" },
      as: :json
    assert_response :created
    @auth_headers = { "Authorization" => "Bearer #{JSON.parse(response.body).fetch('token')}" }
  end
end
