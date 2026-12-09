require "test_helper"
require "vips"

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

  test "tenant profile photo uploads are decoded and re-encoded before storage" do
    png = Vips::Image.black(2, 2).write_to_buffer(".png")
    upload = uploaded_file(png, "image/png", "avatar.png")

    patch "/api/v1/tenant/profile",
      params: { profile: { phone_number: nil }, profile_photo: upload },
      headers: tenant_headers

    assert_response :success
    blob = @tenant_profile.reload.profile_photo.blob
    assert_equal "image/png", blob.content_type
    assert_equal "avatar.png", blob.filename.to_s
    decoded = Vips::Image.new_from_buffer(blob.download, "")
    assert_equal 2, decoded.width
    assert_equal 2, decoded.height
  end

  test "tenant profile photo uploads reject content that only claims to be an image" do
    upload = uploaded_file("<html>not an image</html>", "image/png", "avatar.png")

    patch "/api/v1/tenant/profile",
      params: { profile: { phone_number: nil }, profile_photo: upload },
      headers: tenant_headers

    assert_response :unprocessable_entity
    assert_not @tenant_profile.reload.profile_photo.attached?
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

  test "tenant cannot download maintenance evidence for another reporter through a shared property" do
    other_user = create_user(@organization, "other-tenant")
    other_party = @organization.parties.create!(
      party_type: "individual",
      name: "Other Tenant"
    )
    other_account = PartyAccount.create!(
      organization: @organization,
      user: other_user,
      party: other_party,
      status: "verified",
      verified_by: @admin,
      verified_at: Time.current
    )
    TenantProfile.create!(
      organization: @organization,
      party_account: other_account
    )

    other_unit = @property.buildings.first.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "3B",
      unit_type: "residential"
    )
    other_lease = Lease.create!(
      organization: @organization,
      property: @property,
      unit: other_unit,
      tenant: other_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 5_000,
      rent_currency: "ZAR"
    )

    request = MaintenanceRequest.create!(
      organization: @organization,
      property: @property,
      unit: other_unit,
      lease: other_lease,
      reported_by: other_user,
      title: "Other tenant's maintenance request",
      description: "A request reported by another tenant.",
      priority: "medium",
      status: "open",
      source_type: "tenant_request",
      reported_at: Time.current
    )

    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("maintenance evidence"),
      filename: "maintenance-evidence.txt",
      content_type: "text/plain"
    )

    document = Document.create!(
      organization: @organization,
      property: @property,
      lease: @lease,
      maintenance_request: request,
      uploaded_by: @admin,
      published_by: @admin,
      published_at: Time.current,
      visibility: "tenant_visible",
      document_type: "other",
      title: "Maintenance evidence",
      storage_key: blob.key
    )

    get "/api/v1/tenant/documents/#{document.id}/download",
      headers: tenant_headers

    assert_response :not_found
  end

  test "tenant cannot download another tenant's lease document through a shared property" do
    other_party = @organization.parties.create!(
      party_type: "individual",
      name: "Another unit tenant"
    )
    other_unit = @property.buildings.first.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "3C",
      unit_type: "residential"
    )
    other_lease = Lease.create!(
      organization: @organization,
      property: @property,
      unit: other_unit,
      tenant: other_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 6000,
      rent_currency: "ZAR"
    )
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("%PDF-1.4 other tenant lease"),
      filename: "other-tenant-lease.pdf",
      content_type: "application/pdf"
    )
    document = Document.create!(
      organization: @organization,
      property: @property,
      lease: other_lease,
      uploaded_by: @admin,
      published_by: @admin,
      published_at: Time.current,
      visibility: "tenant_visible",
      document_type: "lease",
      title: "Another tenant's lease",
      storage_key: blob.key
    )

    get "/api/v1/tenant/documents/#{document.id}/download",
      headers: tenant_headers

    assert_response :not_found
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
    png = [137, 80, 78, 71, 13, 10, 26, 10].pack("C*") + "tenant photo"
    photo.photo.attach(
      io: StringIO.new(png),
      filename: "property.png",
      content_type: "image/png"
    )
    photo.save!

    get "/api/v1/tenant/properties/#{@property.id}/photos/#{photo.id}/download",
      headers: tenant_headers

    assert_response :success
    assert_equal png, response.body
    assert_match(/\Ainline;/, response.headers["Content-Disposition"])
    assert_equal "image/png", response.media_type
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert_equal "private, no-store", response.headers["Cache-Control"]

    internal_photo = PropertyPhoto.new(
      organization: @organization,
      property: @property,
      uploaded_by: @admin,
      visibility: "internal"
    )
    internal_photo.photo.attach(
      io: StringIO.new("internal photo"),
      filename: "internal.png",
      content_type: "image/png"
    )
    internal_photo.save!

    get "/api/v1/tenant/properties/#{@property.id}/photos/#{internal_photo.id}/download",
      headers: tenant_headers

    assert_response :not_found
  end


  test "tenant cannot access another tenant's lease, renewal proposal, or notification IDs" do
    other_user = create_user(@organization, "other-workflow-tenant")
    other_party = @organization.parties.create!(
      party_type: "individual",
      name: "Other Workflow Tenant"
    )
    other_account = PartyAccount.create!(
      organization: @organization,
      party: other_party,
      user: other_user,
      status: "verified",
      verified_by: @admin,
      verified_at: Time.current
    )
    other_profile = TenantProfile.create!(
      organization: @organization,
      party_account: other_account
    )
    other_lease = Lease.create!(
      organization: @organization,
      property: @property,
      unit: @unit,
      tenant: other_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 6000,
      rent_currency: "ZAR"
    )
    proposal = LeaseRenewalProposal.create!(
      organization: @organization,
      lease: other_lease,
      created_by: @admin,
      proposed_start_date: other_lease.end_date + 1.day,
      proposed_end_date: other_lease.end_date + 1.year,
      proposed_monthly_rent: 6500,
      rent_currency: "ZAR",
      status: "offered",
      expires_at: 7.days.from_now
    )
    notification = TenantNotification.create!(
      organization: @organization,
      tenant_profile: other_profile,
      lease: other_lease,
      notification_type: "lease_expiring",
      title: "Other tenant lease reminder",
      body: "This notification belongs to another tenant."
    )

    get "/api/v1/tenant/leases/#{other_lease.id}", headers: tenant_headers
    assert_response :not_found

    post "/api/v1/tenant/leases/#{other_lease.id}/extension_requests",
      params: {
        extension_request: {
          requested_end_date: (other_lease.end_date + 3.months).to_s
        }
      },
      headers: tenant_headers,
      as: :json
    assert_response :not_found
    assert_equal 0, LeaseExtensionRequest.where(lease_id: other_lease.id).count

    post "/api/v1/tenant/renewal_proposals/#{proposal.id}/accept",
      headers: tenant_headers,
      as: :json
    assert_response :not_found
    assert_equal "offered", proposal.reload.status

    patch "/api/v1/tenant/notifications/#{notification.id}/read",
      headers: tenant_headers
    assert_response :not_found
    assert_nil notification.reload.read_at
  end


  test "tenant cannot download documents or photos from another organization" do
    other_organization = Organization.create!(name: "Foreign organization #{SecureRandom.hex(4)}")
    other_admin = create_user(other_organization, "foreign-admin", organization_role: "administrator")
    other_property = other_organization.properties.create!(
      name: "Foreign property",
      property_type: "residential"
    )
    other_building = other_property.buildings.create!(organization: other_organization, name: "Main")
    other_unit = other_building.units.create!(
      organization: other_organization,
      property: other_property,
      unit_number: "99",
      unit_type: "residential"
    )
    other_party = other_organization.parties.create!(party_type: "individual", name: "Foreign tenant")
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
    document_blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("%PDF-1.4\\nforeign"),
      filename: "foreign.pdf",
      content_type: "application/pdf"
    )
    document = Document.create!(
      organization: other_organization,
      property: other_property,
      lease: other_lease,
      uploaded_by: other_admin,
      published_by: other_admin,
      published_at: Time.current,
      visibility: "tenant_visible",
      document_type: "lease",
      title: "Foreign lease",
      storage_key: document_blob.key,
      content_type: document_blob.content_type,
      file_size_bytes: document_blob.byte_size
    )
    photo = PropertyPhoto.new(
      organization: other_organization,
      property: other_property,
      uploaded_by: other_admin,
      published_by: other_admin,
      published_at: Time.current,
      visibility: "tenant_visible"
    )
    photo.photo.attach(
      io: StringIO.new([137, 80, 78, 71, 13, 10, 26, 10].pack("C*") + "foreign photo"),
      filename: "foreign.png",
      content_type: "image/png"
    )
    photo.save!

    get "/api/v1/tenant/documents/#{document.id}/download", headers: tenant_headers
    assert_response :not_found

    get "/api/v1/tenant/properties/#{other_property.id}/photos/#{photo.id}/download",
      headers: tenant_headers
    assert_response :not_found
  end

  private

  def uploaded_file(contents, content_type, filename)
    tempfile = Tempfile.new([ "tenant-profile", File.extname(filename) ])
    tempfile.binmode
    tempfile.write(contents)
    tempfile.rewind
    Rack::Test::UploadedFile.new(tempfile, content_type, true, original_filename: filename)
  end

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
