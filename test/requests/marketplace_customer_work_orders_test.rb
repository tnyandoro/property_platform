require "test_helper"

class MarketplaceCustomerWorkOrdersTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: @currency
    )
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)
    @organization = Organization.create!(name: "Customer work orders #{SecureRandom.hex(3)}")
    @customer = create_user(@organization, "customer")
    @vendor = VendorBusiness.create!(
      business_name: "Tracking Vendor #{SecureRandom.hex(3)}",
      slug: "tracking-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country,
      contact_email: "tracking-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @vendor_membership = @vendor.vendor_memberships.create!(user: @customer, role: "owner")
  end

  test "lists work orders for the signed-in customer" do
    work_order = create_work_order(user: @customer)

    get "/api/v1/marketplace/customer/work_orders",
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal [ work_order.id ], data.map { |item| item.fetch("id") }
    assert_equal "Electrical work", data.first.fetch("subject")
    assert_equal @vendor.business_name, data.first.dig("vendor", "name")
    assert_equal "scheduled", data.first.fetch("status")
  end

  test "lists organisation work orders for an active organisation member" do
    work_order = create_work_order(user: nil, organization: @organization)
    member = create_user(@organization, "member")

    get "/api/v1/marketplace/customer/work_orders",
      headers: bearer_headers(access_token(member)), as: :json

    assert_response :success
    assert_equal [ work_order.id ], response.parsed_body.fetch("data").map { |item| item.fetch("id") }
  end

  test "does not expose work orders belonging to another customer or organisation" do
    other_organization = Organization.create!(name: "Other customer #{SecureRandom.hex(3)}")
    create_work_order(user: create_user(other_organization, "other"))

    get "/api/v1/marketplace/customer/work_orders",
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success
    assert_empty response.parsed_body.fetch("data")
  end

  test "requires property-level access for work orders linked to a property" do
    property = @organization.properties.create!(name: "Restricted property", property_type: "residential")
    work_order = create_work_order(user: @customer, organization: @organization, property: property)

    get "/api/v1/marketplace/customer/work_orders",
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success
    assert_empty response.parsed_body.fetch("data")

    administrator = create_user(@organization, "administrator", role: "administrator")
    get "/api/v1/marketplace/customer/work_orders",
      headers: bearer_headers(access_token(administrator)), as: :json

    assert_response :success
    assert_equal [ work_order.id ], response.parsed_body.fetch("data").map { |item| item.fetch("id") }
  end

  test "requires authentication" do
    get "/api/v1/marketplace/customer/work_orders", as: :json

    assert_response :unauthorized
  end

  test "customer tracking is read only" do
    work_order = create_work_order(user: @customer)

    patch "/api/v1/marketplace/customer/work_orders/#{work_order.id}",
      params: { status: "completed" },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :not_found
    assert_equal "scheduled", work_order.reload.status
  end

  test "customer can confirm completed work and response history is returned" do
    work_order = create_work_order(user: @customer)
    work_order.start!
    work_order.complete!(note: "All tests passed")

    post "/api/v1/marketplace/customer/work_orders/#{work_order.id}/responses",
      params: { response_type: "confirmed" },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :created
    assert_equal "confirmed", response.parsed_body.dig("data", "response_type")

    get "/api/v1/marketplace/customer/work_orders",
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success
    history = response.parsed_body.fetch("data").first.fetch("customer_responses")
    assert_equal [ "confirmed" ], history.map { |entry| entry.fetch("response_type") }
  end

  test "customer can report an issue with a required explanation" do
    work_order = create_work_order(user: @customer)
    work_order.start!
    work_order.complete!

    post "/api/v1/marketplace/customer/work_orders/#{work_order.id}/responses",
      params: { response_type: "issue_reported" },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :unprocessable_entity

    post "/api/v1/marketplace/customer/work_orders/#{work_order.id}/responses",
      params: { response_type: "issue_reported", note: "The installation is incomplete." },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :created
    assert_equal "issue_reported", response.parsed_body.dig("data", "response_type")
    assert_equal "in_progress", work_order.reload.status
    assert_nil work_order.completed_at

    work_order.complete!(note: "The reported issue has been fixed")
    assert_equal "completed", work_order.reload.status
    assert_equal 1, work_order.customer_responses.count
  end

  test "customer cannot respond to another customer's work order" do
    other_organization = Organization.create!(name: "Private work order #{SecureRandom.hex(3)}")
    work_order = create_work_order(user: create_user(other_organization, "other"))
    work_order.start!
    work_order.complete!

    post "/api/v1/marketplace/customer/work_orders/#{work_order.id}/responses",
      params: { response_type: "confirmed" },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :not_found
    assert_empty work_order.customer_responses
  end

  test "customer cannot respond before vendor marks work completed" do
    work_order = create_work_order(user: @customer)

    post "/api/v1/marketplace/customer/work_orders/#{work_order.id}/responses",
      params: { response_type: "confirmed" },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :conflict
    assert_empty work_order.customer_responses
  end

  test "customer cannot add further responses after confirming completion" do
    work_order = create_work_order(user: @customer)
    work_order.start!
    work_order.complete!
    work_order.customer_responses.create!(user: @customer, response_type: "confirmed")

    post "/api/v1/marketplace/customer/work_orders/#{work_order.id}/responses",
      params: { response_type: "issue_reported", note: "A later issue" },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :conflict
    assert_equal 1, work_order.customer_responses.count
  end

  private

  def create_user(organization, prefix, role: "member")
    user = User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize, last_name: "Customer",
      password: "password123", email_verified_at: Time.current,
      skip_initial_organization_membership: true
    )
    organization&.organization_memberships&.create!(user: user, role: role, status: "active")
    user
  end

  def create_work_order(user:, organization: nil, property: nil)
    enquiry = @vendor.vendor_enquiries.create!(
      user: user, organization: organization, property: property,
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
    quote.decide!(decision: "accepted")
    VendorWorkOrder.find_by!(vendor_quote: quote)
  end

  def access_token(user)
    membership = user.organization_memberships.active.first
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id,
        organization_id: membership&.organization_id,
        membership_id: membership&.id,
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
