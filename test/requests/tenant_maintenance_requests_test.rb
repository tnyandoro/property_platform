require "test_helper"
require "vips"

class TenantMaintenanceRequestsTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Tenant maintenance #{SecureRandom.hex(4)}")
    @manager = create_user(@organization, "manager", organization_role: "administrator")
    @tenant_user = create_user(@organization, "tenant")
    @tenant_user.update!(email_verified_at: Time.current)
    @property = @organization.properties.create!(
      name: "Garden House",
      property_type: "residential",
      address_line_1: "14 Garden Road",
      city: "Harare"
    )
    building = @property.buildings.create!(organization: @organization, name: "Main")
    @unit = building.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "4B",
      unit_type: "residential"
    )
    @tenant_party = @organization.parties.create!(party_type: "individual", name: "Tenant Person")
    account = PartyAccount.create!(
      organization: @organization,
      user: @tenant_user,
      party: @tenant_party,
      status: "verified",
      verified_by: @manager,
      verified_at: Time.current
    )
    TenantProfile.create!(organization: @organization, party_account: account)
    @lease = create_lease(@tenant_party, @unit)
  end

  test "tenant can submit a maintenance request against their active lease" do
    assert_difference("MaintenanceRequest.count", 1) do
      post "/api/v1/tenant/maintenance_requests",
        params: {
          maintenance_request: {
            lease_id: @lease.id,
            description: "The kitchen tap is leaking.",
            category: "plumbing",
            priority: "high"
          }
        },
        headers: authenticate_as(@tenant_user, workspace: "tenant"),
        as: :json
    end

    assert_response :created
    payload = response.parsed_body
    request = MaintenanceRequest.order(:created_at).last

    assert_equal @lease.id, payload.fetch("lease_id")
    assert_equal "The kitchen tap is leaking.", payload.fetch("title")
    assert_equal "The kitchen tap is leaking.", payload.fetch("description")
    assert_equal "submitted", payload.fetch("status")
    assert_equal "tenant_request", request.source_type
    assert_equal "open", request.status
    assert_equal @tenant_user.id, request.reported_by_id
    assert_equal @organization.id, request.organization_id
    assert_equal @property.id, request.property_id
    assert_equal @unit.id, request.unit_id
    assert_equal @lease.id, request.lease_id
    assert_equal "undetermined", request.classification
    assert_equal "unknown", request.suggested_responsibility
    assert_equal "pending_review", request.responsibility_status
    assert_nil request.estimated_cost
    assert_nil request.approved_cost
    assert_nil request.actual_cost
    assert_nil request.assigned_to_id
  end

  test "tenant cannot submit against another tenant's lease" do
    other_user = create_user(@organization, "other-tenant")
    other_party = @organization.parties.create!(party_type: "individual", name: "Other Tenant")
    account = PartyAccount.create!(
      organization: @organization,
      user: other_user,
      party: other_party,
      status: "verified",
      verified_by: @manager,
      verified_at: Time.current
    )
    TenantProfile.create!(organization: @organization, party_account: account)
    other_lease = create_lease(other_party, @unit)

    assert_no_difference("MaintenanceRequest.count") do
      post "/api/v1/tenant/maintenance_requests",
        params: {
          maintenance_request: {
            lease_id: other_lease.id,
            description: "Please repair the window."
          }
        },
        headers: authenticate_as(@tenant_user, workspace: "tenant"),
        as: :json
    end

    assert_response :not_found
  end

  test "tenant cannot submit against an expired or future lease" do
    expired_lease = create_lease(@tenant_party, @unit, start_date: 2.years.ago.to_date, end_date: 1.year.ago.to_date)

    assert_no_difference("MaintenanceRequest.count") do
      post "/api/v1/tenant/maintenance_requests",
        params: {
          maintenance_request: {
            lease_id: expired_lease.id,
            description: "Please repair the window."
          }
        },
        headers: authenticate_as(@tenant_user, workspace: "tenant"),
        as: :json
    end

    assert_response :not_found
  end

  test "tenant cannot supply management, property or identity fields" do
    assert_no_difference("MaintenanceRequest.count") do
      post "/api/v1/tenant/maintenance_requests",
        params: {
          maintenance_request: {
            lease_id: @lease.id,
            description: "Please repair the window.",
            property_id: SecureRandom.uuid,
            reported_by_id: @manager.id,
            status: "approved",
            estimated_cost: 500
          }
        },
        headers: authenticate_as(@tenant_user, workspace: "tenant"),
        as: :json
    end

    assert_response :unprocessable_entity
    assert_includes response.parsed_body.fetch("error"), "property_id"
    assert_includes response.parsed_body.fetch("error"), "status"
  end

  test "tenant can list and view only their own submitted requests" do
    own_request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Leaking tap")
    other_user = create_user(@organization, "other-tenant")
    other_party = @organization.parties.create!(party_type: "individual", name: "Other Tenant")
    account = PartyAccount.create!(
      organization: @organization,
      user: other_user,
      party: other_party,
      status: "verified",
      verified_by: @manager,
      verified_at: Time.current
    )
    TenantProfile.create!(organization: @organization, party_account: account)
    other_lease = create_lease(other_party, @unit)
    other_request = create_tenant_request(other_user, other_party, other_lease, "Other tenant request")

    headers = authenticate_as(@tenant_user, workspace: "tenant")
    get "/api/v1/tenant/maintenance_requests", headers: headers

    assert_response :success
    assert_equal [own_request.id], response.parsed_body.pluck("id")

    get "/api/v1/tenant/maintenance_requests/#{own_request.id}", headers: headers
    assert_response :success
    assert_equal own_request.id, response.parsed_body.fetch("id")

    get "/api/v1/tenant/maintenance_requests/#{other_request.id}", headers: headers
    assert_response :not_found
  end

  test "management workspace token cannot use tenant maintenance endpoints" do
    post "/api/v1/tenant/maintenance_requests",
      params: {
        maintenance_request: {
          lease_id: @lease.id,
          description: "Please repair the window."
        }
      },
      headers: authenticate_as(@tenant_user, workspace: "management"),
      as: :json

    assert_response :forbidden
  end

  test "tenant must provide a description and an eligible lease" do
    assert_no_difference("MaintenanceRequest.count") do
      post "/api/v1/tenant/maintenance_requests",
        params: { maintenance_request: { lease_id: @lease.id, description: " " } },
        headers: authenticate_as(@tenant_user, workspace: "tenant"),
        as: :json
    end

    assert_response :unprocessable_entity
  end


  test "tenant cannot list or download another tenant's maintenance evidence" do
    own_request = create_tenant_request(@tenant_user, @tenant_party, @lease, "My leaking tap")

    other_user = create_user(@organization, "other-evidence-tenant")
    other_party = @organization.parties.create!(party_type: "individual", name: "Other Evidence Tenant")
    account = PartyAccount.create!(
      organization: @organization,
      user: other_user,
      party: other_party,
      status: "verified",
      verified_by: @manager,
      verified_at: Time.current
    )
    TenantProfile.create!(organization: @organization, party_account: account)
    other_lease = create_lease(other_party, @unit)
    other_request = create_tenant_request(other_user, other_party, other_lease, "Other tenant leak")

    own_document = create_tenant_evidence_document(own_request, @tenant_user)
    other_document = create_tenant_evidence_document(other_request, other_user)
    internal_document = create_tenant_evidence_document(own_request, @tenant_user)
    internal_document.update!(visibility: "internal", published_by: nil, published_at: nil)
    headers = authenticate_as(@tenant_user, workspace: "tenant")

    get "/api/v1/tenant/maintenance_requests/#{other_request.id}/documents", headers: headers
    assert_response :not_found

    get "/api/v1/tenant/maintenance_requests/#{own_request.id}/documents", headers: headers
    assert_response :success
    assert_equal [own_document.id], response.parsed_body.pluck("id")
    refute_includes response.parsed_body.pluck("id"), other_document.id
    refute_includes response.parsed_body.pluck("id"), internal_document.id

    get "/api/v1/tenant/documents/#{other_document.id}/download", headers: headers
    assert_response :not_found

    get "/api/v1/tenant/documents/#{internal_document.id}/download", headers: headers
    assert_response :not_found
  end

  test "tenant document downloads stay authenticated and force safe attachment headers" do
    request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Download evidence")
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("%PDF-1.4\\nexample"),
      filename: "evidence.pdf",
      content_type: "application/pdf"
    )
    document = create_tenant_evidence_document(request, @tenant_user)
    document.update!(storage_key: blob.key, file_size_bytes: blob.byte_size)

    get "/api/v1/tenant/documents/#{document.id}/download",
      headers: authenticate_as(@tenant_user, workspace: "tenant")

    assert_response :success
    assert_equal "%PDF-1.4\\nexample", response.body
    assert_match(/\Aattachment;/, response.headers["Content-Disposition"])
    assert_equal "application/octet-stream", response.media_type
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert_equal "private, no-store", response.headers["Cache-Control"]
    assert_nil response.headers["Location"]
  end

  test "tenant evidence upload rejects a spoofed MIME type without storing a blob" do
    request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Upload validation")
    file = uploaded_file("plain text pretending to be a PDF", "application/pdf", "evidence.pdf")

    assert_no_difference("ActiveStorage::Blob.count") do
      post "/api/v1/tenant/maintenance_requests/#{request.id}/documents",
        params: { file: file },
        headers: authenticate_as(@tenant_user, workspace: "tenant")
    end

    assert_response :unprocessable_entity
    assert_equal "Unsupported document file type.", response.parsed_body.fetch("error")
  end

  test "tenant evidence upload rejects files over 10 MiB before creating a blob" do
    request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Oversized upload")
    file = uploaded_file("x" * (10.megabytes + 1), "application/pdf", "large.pdf")

    assert_no_difference("ActiveStorage::Blob.count") do
      post "/api/v1/tenant/maintenance_requests/#{request.id}/documents",
        params: { file: file },
        headers: authenticate_as(@tenant_user, workspace: "tenant")
    end

    assert_response :payload_too_large
  end

  test "tenant can upload a content-verified PNG as maintenance evidence" do
    request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Photo evidence")
    png = Vips::Image.black(1, 1).write_to_buffer(".png")
    file = uploaded_file(png, "image/png", "leak-photo.png")

    post "/api/v1/tenant/maintenance_requests/#{request.id}/documents",
      params: { file: file },
      headers: authenticate_as(@tenant_user, workspace: "tenant")

    assert_response :created
    document = Document.find(response.parsed_body.fetch("id"))
    assert_equal "image/png", document.content_type
    assert_equal "tenant_visible", document.visibility
  end


  test "tenant evidence upload rejects a structurally invalid PDF without storing a blob" do
    request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Malformed PDF")
    file = uploaded_file("%PDF-1.4\\nnot a valid PDF structure\\n%%EOF", "application/pdf", "broken.pdf")

    assert_no_difference("ActiveStorage::Blob.count") do
      post "/api/v1/tenant/maintenance_requests/#{request.id}/documents",
        params: { file: file },
        headers: authenticate_as(@tenant_user, workspace: "tenant")
    end

    assert_response :unprocessable_entity
    assert_match(/PDF/, response.parsed_body.fetch("error"))
  end

  test "tenant evidence upload purges a blob when document validation fails" do
    request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Failed document save")
    pdf = valid_pdf
    file = uploaded_file(pdf, "application/pdf", "evidence.pdf")

    assert_no_difference(["Document.count", "ActiveStorage::Blob.count"]) do
      post "/api/v1/tenant/maintenance_requests/#{request.id}/documents",
        params: { file: file, title: "x" * 256 },
        headers: authenticate_as(@tenant_user, workspace: "tenant")
    end

    assert_response :unprocessable_entity
  end

  test "tenant evidence upload stores a content-verified PDF as tenant-visible evidence" do
    request = create_tenant_request(@tenant_user, @tenant_party, @lease, "Valid upload")
    pdf = valid_pdf
    file = uploaded_file(pdf, "application/pdf", "evidence.pdf")

    assert_difference("Document.count", 1) do
      assert_difference("ActiveStorage::Blob.count", 1) do
        post "/api/v1/tenant/maintenance_requests/#{request.id}/documents",
          params: {
            file: file,
            visibility: "internal",
            published_by_id: @manager.id,
            organization_id: SecureRandom.uuid,
            property_id: SecureRandom.uuid
          },
          headers: authenticate_as(@tenant_user, workspace: "tenant")
      end
    end

    assert_response :created
    document = Document.find(response.parsed_body.fetch("id"))
    assert_equal "application/pdf", document.content_type
    assert_equal "tenant_visible", document.visibility
    assert_equal @tenant_user.id, document.uploaded_by_id
    assert_equal @tenant_user.id, document.published_by_id
    assert_equal request.id, document.maintenance_request_id
  end

  private

  def valid_pdf
    objects = [
      "<< /Type /Catalog /Pages 2 0 R >>",
      "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
      "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << >> >>"
    ]
    pdf = "%PDF-1.4\\n".b
    offsets = objects.each_with_index.map do |object, index|
      offset = pdf.bytesize
      pdf << "#{index + 1} 0 obj\\n#{object}\\nendobj\\n"
      offset
    end
    xref_offset = pdf.bytesize
    pdf << "xref\\n0 4\\n0000000000 65535 f \\n"
    offsets.each { |offset| pdf << format("%010d 00000 n \\n", offset) }
    pdf << "trailer\\n<< /Size 4 /Root 1 0 R >>\\nstartxref\\n#{xref_offset}\\n%%EOF\\n"
    pdf
  end

  def uploaded_file(contents, content_type, filename)
    tempfile = Tempfile.new([ "tenant-upload", File.extname(filename) ])
    tempfile.binmode
    tempfile.write(contents)
    tempfile.rewind
    Rack::Test::UploadedFile.new(
      tempfile,
      content_type,
      true,
      original_filename: filename
    )
  end

  def create_tenant_evidence_document(request, user)
    Document.create!(
      organization: @organization,
      property: @property,
      maintenance_request: request,
      uploaded_by: user,
      document_type: "other",
      title: "Tenant evidence",
      storage_key: "tenant-evidence-#{SecureRandom.hex(8)}",
      content_type: "application/pdf",
      file_size_bytes: 128,
      visibility: "tenant_visible",
      published_by: user,
      published_at: Time.current
    )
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

  def create_lease(tenant_party, unit, start_date: Date.current, end_date: 1.year.from_now.to_date)
    Lease.create!(
      organization: @organization,
      property: @property,
      unit: unit,
      tenant: tenant_party,
      status: "active",
      lease_type: "fixed_term",
      start_date: start_date,
      end_date: end_date,
      monthly_rent: 5_000,
      rent_currency: "ZAR"
    )
  end

  def create_tenant_request(user, tenant_party, lease, description)
    MaintenanceRequest.create!(
      organization: @organization,
      property: @property,
      unit: lease.unit,
      lease: lease,
      reported_by: user,
      title: description,
      description: description,
      priority: "medium",
      status: "open",
      source_type: "tenant_request",
      reported_at: Time.current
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
