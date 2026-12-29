require "test_helper"

class MarketplaceVendorRegistrationsTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: @currency
    )
    @email = "new-vendor-#{SecureRandom.hex(4)}@example.com"
    @params = {
      owner: {
        first_name: "Vendor", last_name: "Owner", email: @email,
        password: "SecurePass123!", password_confirmation: "SecurePass123!"
      },
      business: {
        business_name: "New Electrical Services", business_type: "sole_trader",
        country_iso_code: @country.iso_code, contact_email: @email,
        contact_phone: "+27123456789"
      }
    }
  end

  test "registers a pending vendor business and owner without signing the user in" do
    assert_enqueued_jobs 1 do
      post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json
    end

    assert_response :created, response.body
    body = response.parsed_body
    assert_equal @email, body.fetch("email")
    assert_equal "pending", body.dig("vendor_business", "status")
    assert body.dig("vendor_business", "id").present?
    assert_nil body["token"]

    user = User.find_by!(email: @email)
    assert_nil user.email_verified_at
    assert user.email_verification_token_digest.present?
    membership = user.vendor_memberships.sole
    assert_equal "owner", membership.role
    assert_equal "active", membership.status
    assert_equal "pending", membership.vendor_business.status
    application = membership.vendor_business.vendor_verification_applications.sole
    assert_equal "draft", application.status
    assert_empty application.vendor_verification_documents
    assert_nil user.legacy_organization
  end

  test "normalizes owner and business contact emails" do
    @params[:owner][:email] = "  #{@email.upcase}  "
    @params[:business][:contact_email] = "  #{@email.upcase}  "

    post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json

    assert_response :created
    assert_equal @email, User.find_by!(email: @email).email
    assert_equal @email, VendorBusiness.find_by!(contact_email: @email).contact_email
  end

  test "rejects an email already used by another workspace" do
    organization = Organization.create!(name: "Existing vendor registration account")
    existing = User.create!(
      legacy_organization: organization, first_name: "Existing", last_name: "User",
      email: @email, password: "SecurePass123!", password_confirmation: "SecurePass123!"
    )
    assert existing.persisted?

    post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json

    assert_response :unprocessable_entity
    assert_equal 0, VendorBusiness.where(contact_email: @email).count
  end

  test "rejects invalid business type and incomplete registration details" do
    @params[:business][:business_type] = "unregistered_type"
    post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json
    assert_response :unprocessable_entity

    @params[:business][:business_type] = "company"
    @params[:business][:registration_number] = "REG-123"
    post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json
    assert_response :unprocessable_entity
  end

  test "rejects unsupported country and weak passwords" do
    @params[:business][:country_iso_code] = "ZZ"
    post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json
    assert_response :unprocessable_entity

    @params[:business][:country_iso_code] = @country.iso_code
    @params[:owner][:password] = "short"
    @params[:owner][:password_confirmation] = "short"
    post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json
    assert_response :unprocessable_entity
  end

  test "creates the vendor account but reports when verification delivery cannot be scheduled" do
    failed_job = Struct.new(:successfully_enqueued?).new(false)

    with_stubbed_method(DeliverEmailVerificationJob, :perform_later, ->(*_args) { failed_job }) do
      post "/api/v1/marketplace/vendor/registrations", params: @params, as: :json
    end

    assert_response :created
    assert_match(/verification email delivery could not be scheduled/,
      response.parsed_body.fetch("message"))

    user = User.find_by!(email: @email)
    assert user.email_verification_token_digest.present?
    assert user.email_verification_sent_at.present?
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
