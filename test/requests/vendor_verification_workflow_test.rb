require "test_helper"
require "tempfile"
require "stringio"

class VendorVerificationWorkflowTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country",
      phone_calling_code: "+999", default_currency: currency
    )
    @organization = Organization.create!(name: "Verification tests #{SecureRandom.hex(3)}")
    @owner = create_user("owner")
    @manager = create_user("manager")
    @staff = create_user("staff")
    @admin = create_user("admin")
    @outsider = create_user("outsider")

    @business = VendorBusiness.create!(
      business_name: "Verification Vendor #{SecureRandom.hex(3)}",
      slug: "verification-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: @country,
      contact_email: "verification-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      description: "Electrical installation, repairs, and maintenance.",
      status: "pending"
    )
    @business.vendor_memberships.create!(user: @owner, role: "owner")
    @business.vendor_memberships.create!(user: @manager, role: "manager")
    @business.vendor_memberships.create!(user: @staff, role: "staff")
    @application = @business.vendor_verification_applications.create!(status: "draft")

    PlatformAdministratorGrant.create!(
      user: @admin, granted_by: @admin, reason: "Verification workflow integration tests"
    )

    category = ServiceCategory.create!(
      name: "Electrical services",
      slug: "verification-electrical-#{SecureRandom.hex(3)}",
      position: 1,
      active: true
    )
    @business.service_categories << category
    @business.vendor_service_areas.create!(
      country: @country, city: "Johannesburg", suburb: "Fourways"
    )
  end

  test "vendor can see verification progress without exposing storage identifiers" do
    get verification_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal "pending", data.fetch("business_status")
    assert_equal "draft", data.dig("application", "status")
    assert_nil data.dig("application", "documents").first
  end

  test "staff cannot view or submit private verification details" do
    headers = bearer_headers(vendor_access_token(@staff))
    get verification_path, headers: headers, as: :json
    assert_response :forbidden

    post submit_path, headers: headers, as: :json
    assert_response :forbidden
    assert_equal "draft", @application.reload.status
  end

  test "uploads verification documents as authenticated private assets and queues scanning" do
    cloudinary_upload_options = nil
    queued_document_id = nil

    Tempfile.create(["business-registration", ".pdf"]) do |tempfile|
      tempfile.binmode
      tempfile.write("%PDF-1.7\nTest verification document")
      tempfile.flush
      upload = Rack::Test::UploadedFile.new(
        tempfile,
        "application/pdf",
        true,
        original_filename: "business-registration.pdf"
      )

      with_stubbed_method(Cloudinary::Uploader, :upload, lambda { |io, options|
        cloudinary_upload_options = options
        {
          "asset_id" => SecureRandom.hex(16),
          "public_id" => options.fetch(:public_id),
          "resource_type" => options.fetch(:resource_type),
          "type" => options.fetch(:type),
          "bytes" => io.size
        }
      }) do
        with_stubbed_method(ScanVendorVerificationDocumentJob, :perform_later, ->(id) { queued_document_id = id }) do
          post "#{verification_path}/documents",
            params: { document_type: "business_registration", file: upload },
            headers: bearer_headers(vendor_access_token(@owner))
        end
      end
    end

    assert_response :created
    assert_equal "authenticated", cloudinary_upload_options.fetch(:type)
    assert_equal "raw", cloudinary_upload_options.fetch(:resource_type)
    document = @application.vendor_verification_documents.sole
    assert_equal "pending", document.scan_status
    assert_equal document.id, queued_document_id
    assert_equal document.id, response.parsed_body.dig("data", "id")
    assert_not_includes response.body, document.asset_public_id
    assert_not_includes response.body, document.asset_id
  end

  test "documents remain pending when no malware scanner is configured" do
    document = create_document(@application, scan_status: "pending")
    previous_host = ENV.delete("CLAMAV_HOST")

    begin
      with_stubbed_method(VendorVerificationDocumentStorage, :download, ->(_document) { StringIO.new("%PDF-test") }) do
        assert_raises(VendorVerificationDocumentScanner::Unavailable) do
          VendorVerificationDocumentScanner.call(document)
        end
      end
    ensure
      ENV["CLAMAV_HOST"] = previous_host if previous_host
    end

    assert_equal "pending", document.reload.scan_status
  end

  test "submission requires profile completion and a clean scanned document" do
    post submit_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json
    assert_response :unprocessable_entity
    assert_match(/Upload at least one verification document/, response.parsed_body.fetch("error"))

    document = create_document(@application, scan_status: "pending")
    post submit_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json
    assert_response :unprocessable_entity
    assert_match(/pass security scanning/, response.parsed_body.fetch("error"))

    document.update!(scan_status: "clean")
    post submit_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    assert_equal "submitted", @application.reload.status
    assert_equal @owner.id, @application.submitted_by_id
    assert_not_nil @application.submitted_at
    assert_equal @business.description, @application.profile_snapshot.fetch("description")
    assert_equal "pending", @business.reload.status
  end

  test "profile cannot be changed while verification is under review" do
    create_document(@application, scan_status: "clean")
    post submit_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json
    assert_response :success

    patch profile_path,
      params: { vendor_business: { description: "Changed during review." } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :conflict
    assert_equal "Electrical installation, repairs, and maintenance.", @business.reload.description
  end

  test "platform administrator can reject and vendor can resubmit without losing review history" do
    create_document(@application, scan_status: "clean")
    post submit_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json
    assert_response :success

    post "#{platform_application_path}/#{@application.id}/reject",
      params: { notes: "Please provide current registration evidence." },
      headers: bearer_headers(management_access_token(@admin)), as: :json

    assert_response :success
    assert_equal "rejected", @application.reload.status
    assert_equal "rejected", @business.reload.status

    post "/api/v1/marketplace/vendor/login",
      params: { email: @owner.email, password: "password123" }, as: :json
    assert_response :created
    resubmission_token = response.parsed_body.fetch("token")

    review = @application.vendor_verification_review
    assert_equal "rejected", review.decision
    assert_equal @admin.id, review.reviewed_by_id

    patch profile_path,
      params: { vendor_business: { description: "Updated electrical services profile." } },
      headers: bearer_headers(resubmission_token), as: :json

    assert_response :success
    new_application = @business.vendor_verification_applications.draft.sole
    assert_not_equal @application.id, new_application.id

    create_document(new_application, scan_status: "clean")
    post submit_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    assert_equal "submitted", new_application.reload.status
    assert_equal "pending", @business.reload.status
    assert_equal 2, @business.vendor_verification_applications.count
    assert_equal "rejected", @application.reload.status
    assert_equal "Please provide current registration evidence.", review.reload.notes

    get verification_path, headers: bearer_headers(resubmission_token), as: :json
    assert_response :success
    history = response.parsed_body.dig("data", "history")
    assert_equal %w[submitted rejected], history.map { |item| item.fetch("status") }

    assert_not review.update(notes: "Tampered review notes")
    assert_equal "Please provide current registration evidence.", review.reload.notes
  end

  test "platform administrator can approve a submitted application" do
    create_document(@application, scan_status: "clean")
    post submit_path, headers: bearer_headers(vendor_access_token(@owner)), as: :json
    assert_response :success

    post "#{platform_application_path}/#{@application.id}/approve",
      params: { notes: "Business details and supporting documents verified." },
      headers: bearer_headers(management_access_token(@admin)), as: :json

    assert_response :success
    assert_equal "approved", @application.reload.status
    assert_equal "verified", @business.reload.status
    assert_not_nil @business.verified_at
    assert_equal "approved", @application.vendor_verification_review.decision
  end

  test "non platform administrators cannot access verification review queue" do
    get platform_application_path,
      headers: bearer_headers(management_access_token(@manager)), as: :json

    assert_response :forbidden
  end

  test "vendor document access is restricted to its own workspace" do
    other_business = VendorBusiness.create!(
      business_name: "Other Verification Vendor #{SecureRandom.hex(3)}",
      slug: "other-verification-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: @country,
      contact_email: "other-verification-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      status: "pending"
    )
    other_business.vendor_memberships.create!(user: @outsider, role: "owner")

    get "/api/v1/marketplace/vendor_businesses/#{other_business.id}/verification",
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :forbidden
  end

  private

  def create_document(application, scan_status:)
    application.vendor_verification_documents.create!(
      uploaded_by: @owner,
      document_type: "business_registration",
      asset_id: SecureRandom.hex(16),
      asset_public_id: "test/#{SecureRandom.hex(16)}.pdf",
      resource_type: "raw",
      original_filename: "registration.pdf",
      content_type: "application/pdf",
      byte_size: 256,
      checksum: Digest::SHA256.hexdigest("test document"),
      scan_status: scan_status
    )
  end

  def verification_path
    "/api/v1/marketplace/vendor_businesses/#{@business.id}/verification"
  end

  def submit_path
    "#{verification_path}/submit"
  end

  def profile_path
    "/api/v1/marketplace/vendor_businesses/#{@business.id}/profile"
  end

  def platform_application_path
    "/api/v1/platform/vendor_verification_applications"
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

  def vendor_access_token(user, business = @business)
    membership = business.vendor_memberships.find_by!(user: user)
    token_for(
      user,
      workspace: "vendor",
      vendor_business_id: business.id,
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
