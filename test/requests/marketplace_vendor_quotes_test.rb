require "test_helper"

class MarketplaceVendorQuotesTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: @currency
    )
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)
    @organization = Organization.create!(name: "Vendor dashboard #{SecureRandom.hex(3)}")
    @user = @organization.users.create!(
      email: "vendor-user-#{SecureRandom.hex(4)}@example.com",
      first_name: "Vendor", last_name: "User", password: "password123",
      email_verified_at: Time.current, organization_role: "administrator"
    )
    @organization_membership = @user.membership_for(@organization)
    @vendor = VendorBusiness.create!(
      business_name: "Dashboard Vendor #{SecureRandom.hex(3)}",
      slug: "dashboard-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country,
      contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @vendor_membership = @vendor.vendor_memberships.create!(user: @user, role: "owner")
  end

  test "lists only the signed-in user's active vendor memberships" do
    get "/api/v1/marketplace/vendor_businesses/mine", headers: bearer_headers(access_token), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal [ @vendor.id ], data.map { |item| item.fetch("id") }
    assert_equal "owner", data.first.fetch("role")
    assert_equal "verified", data.first.fetch("status")
  end

  test "requires authentication to list vendor memberships" do
    get "/api/v1/marketplace/vendor_businesses/mine", as: :json

    assert_response :unauthorized
  end

  test "allows a customer with a valid response token to view and accept a quote" do
    enquiry = @vendor.vendor_enquiries.create!(
      contact_name: "Customer", contact_email: "customer@example.com",
      contact_phone: "+27111222333", subject: "Electrical work",
      message: "Please quote for electrical work at my property."
    )
    quote = enquiry.vendor_quotes.create!(
      vendor_membership: @vendor_membership, currency: @currency,
      amount_minor_units: 125_500, description: "Supply and installation",
      expires_at: 3.days.from_now
    )
    quote.send_to_customer!
    token = quote.response_token

    get "/api/v1/marketplace/quotes/#{quote.id}/respond",
      params: { token: token }

    assert_response :success, "Unexpected quote response: #{response.status} #{response.body}"
    assert_equal quote.id, response.parsed_body.dig("data", "id")
    assert_equal "sent", response.parsed_body.dig("data", "status")

    post "/api/v1/marketplace/quotes/#{quote.id}/decision",
      params: { token: token, decision: "accepted", response_note: "Approved" },
      as: :json

    assert_response :success
    assert_equal "accepted", quote.reload.status
    assert_equal "won", enquiry.reload.status
  end

  test "allows a vendor manager to revise a draft quotation" do
    enquiry = create_enquiry
    quote = create_quote(enquiry)

    patch "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/quotes/#{quote.id}",
      params: { quote: { amount_minor_units: 150_000, description: "Revised scope", terms: "Updated terms" } },
      headers: bearer_headers(vendor_access_token), as: :json

    assert_response :success
    assert_equal 150_000, quote.reload.amount_minor_units
    assert_equal "Revised scope", quote.description
    assert_equal "Updated terms", quote.terms
    assert_equal "draft", quote.status
  end

  test "allows a vendor manager to withdraw a sent quote and blocks its customer token" do
    enquiry = create_enquiry
    quote = create_quote(enquiry)
    quote.send_to_customer!
    token = quote.response_token

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/quotes/#{quote.id}/withdraw",
      headers: bearer_headers(vendor_access_token), as: :json

    assert_response :success
    assert_equal "withdrawn", response.parsed_body.dig("data", "status")
    assert_equal "in_progress", enquiry.reload.status

    get "/api/v1/marketplace/quotes/#{quote.id}/respond", params: { token: token }
    assert_response :forbidden

    post "/api/v1/marketplace/quotes/#{quote.id}/decision",
      params: { token: token, decision: "accepted" }, as: :json
    assert_response :forbidden
    assert_equal "withdrawn", quote.reload.status
  end

  test "rejects quote response access without a valid token" do
    enquiry = @vendor.vendor_enquiries.create!(
      contact_name: "Customer", contact_email: "customer@example.com",
      contact_phone: "+27111222333", subject: "Electrical work",
      message: "Please quote for electrical work at my property."
    )
    quote = enquiry.vendor_quotes.create!(
      vendor_membership: @vendor_membership, currency: @currency,
      amount_minor_units: 125_500, description: "Supply and installation",
      expires_at: 3.days.from_now
    )
    quote.send_to_customer!

    get "/api/v1/marketplace/quotes/#{quote.id}/respond",
      params: { token: "invalid-token" }

    assert_response :forbidden, "Unexpected invalid-token response: #{response.status} #{response.body}"
  end

  test "creates a vendor work order when the customer accepts a quotation" do
    enquiry = create_enquiry
    quote = create_quote(enquiry)
    quote.send_to_customer!

    post "/api/v1/marketplace/quotes/#{quote.id}/decision",
      params: { token: quote.response_token, decision: "accepted" }, as: :json

    assert_response :success
    work_order = VendorWorkOrder.find_by!(vendor_quote: quote)
    assert_equal "scheduled", work_order.status
    assert_equal enquiry.id, work_order.vendor_enquiry_id
    assert_equal @vendor.id, work_order.vendor_business_id
    assert_equal "won", enquiry.reload.status
  end

  test "allows vendor managers to list and progress work orders" do
    enquiry = create_enquiry
    quote = create_quote(enquiry)
    quote.send_to_customer!
    quote.decide!(decision: "accepted")
    work_order = VendorWorkOrder.find_by!(vendor_quote: quote)
    headers = bearer_headers(vendor_access_token)

    get "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/work_orders", headers: headers
    assert_response :success
    assert_equal work_order.id, response.parsed_body.dig("data", 0, "id")

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/work_orders/#{work_order.id}/start",
      headers: headers, as: :json
    assert_response :success
    assert_equal "in_progress", work_order.reload.status

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/work_orders/#{work_order.id}/complete",
      params: { completion_note: "Tested and handed over" }, headers: headers, as: :json
    assert_response :success
    assert_equal "completed", work_order.reload.status
    assert_equal "Tested and handed over", work_order.completion_note
  end

  test "prevents staff from managing vendor work orders" do
    staff_user = @organization.users.create!(
      email: "vendor-staff-#{SecureRandom.hex(4)}@example.com",
      first_name: "Vendor", last_name: "Staff", password: "password123",
      email_verified_at: Time.current, organization_role: "member"
    )
    @vendor.vendor_memberships.create!(user: staff_user, role: "staff")

    get "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/work_orders",
      headers: bearer_headers(vendor_access_token(user: staff_user, membership: @vendor.vendor_memberships.find_by!(user: staff_user)))
    assert_response :forbidden
  end

  test "vendor token cannot access another vendor quotes" do
    other_vendor = VendorBusiness.create!(
      business_name: "Other Vendor #{SecureRandom.hex(3)}",
      slug: "other-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: @country,
      contact_email: "other-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      status: "verified",
      verified_at: Time.current
    )
    other_vendor.vendor_memberships.create!(user: @user, role: "owner")

    get "/api/v1/marketplace/vendor_businesses/#{other_vendor.id}/enquiries/#{SecureRandom.uuid}/quotes",
      headers: bearer_headers(vendor_access_token), as: :json

    assert_response :forbidden
  end

  test "management workspace token cannot access vendor quote management" do
    patch "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/quotes/#{SecureRandom.uuid}",
      headers: bearer_headers(access_token),
      params: { quote: { amount_minor_units: 150_000 } },
      as: :json

    assert_response :forbidden
  end

  private

  def create_enquiry
    @vendor.vendor_enquiries.create!(
      contact_name: "Customer", contact_email: "customer@example.com",
      contact_phone: "+27111222333", subject: "Electrical work",
      message: "Please quote for electrical work at my property."
    )
  end

  def create_quote(enquiry)
    enquiry.vendor_quotes.create!(
      vendor_membership: @vendor_membership, currency: @currency,
      amount_minor_units: 125_500, description: "Supply and installation",
      expires_at: 3.days.from_now
    )
  end

  def vendor_access_token(user: @user, membership: @vendor_membership)
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id,
        workspace: "vendor",
        vendor_business_id: @vendor.id,
        vendor_membership_id: membership.id
      },
      purpose: :access_token,
      expires_in: 24.hours
    )
  end

  def access_token(user: @user, membership: @organization_membership)
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id,
        organization_id: @organization.id,
        membership_id: membership.id,
        workspace: "management"
      },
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
