require "test_helper"

class MarketplaceVendorWorkOrdersTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: @currency
    )
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)

    @owner = create_user("owner")
    @organization = Organization.create!(name: "Work Orders Management #{SecureRandom.hex(3)}")
    @organization.organization_memberships.create!(user: @owner, role: "member", status: "active")
    @manager = create_user("manager")
    @staff = create_user("staff")

    @vendor = create_vendor("Work Orders Vendor")
    @owner_membership = @vendor.vendor_memberships.create!(user: @owner, role: "owner")
    @vendor.vendor_memberships.create!(user: @manager, role: "manager")
    @vendor.vendor_memberships.create!(user: @staff, role: "staff")

    @work_order = create_work_order
  end

  test "owner can list vendor work orders" do
    get work_orders_path, headers: vendor_headers(@owner), as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal [ @work_order.id ], data.map { |item| item.fetch("id") }
    assert_equal "Electrical work", data.first.fetch("subject")
    assert_equal "scheduled", data.first.fetch("status")
  end

  test "manager can list vendor work orders" do
    get work_orders_path, headers: vendor_headers(@manager), as: :json

    assert_response :success
    assert_equal [ @work_order.id ], response.parsed_body.fetch("data").map { |item| item.fetch("id") }
  end

  test "staff cannot list or modify vendor work orders" do
    headers = vendor_headers(@staff)

    get work_orders_path, headers: headers, as: :json
    assert_response :forbidden

    post "#{work_orders_path}/#{@work_order.id}/start", headers: headers, as: :json
    assert_response :forbidden
    assert_equal "scheduled", @work_order.reload.status
  end

  test "manager can reschedule and start work" do
    headers = vendor_headers(@manager)
    scheduled_for = 2.days.from_now.change(usec: 0)

    patch "#{work_orders_path}/#{@work_order.id}",
      params: { scheduled_for: scheduled_for.iso8601 },
      headers: headers,
      as: :json

    assert_response :success
    assert_equal scheduled_for.to_i, @work_order.reload.scheduled_for.to_i

    post "#{work_orders_path}/#{@work_order.id}/start", headers: headers, as: :json

    assert_response :success
    assert_equal "in_progress", @work_order.reload.status
  end

  test "manager can complete and cancel work orders" do
    headers = vendor_headers(@manager)

    @work_order.start!
    post "#{work_orders_path}/#{@work_order.id}/complete",
      params: { completion_note: "Installation tested and handed over." },
      headers: headers,
      as: :json

    assert_response :success
    assert_equal "completed", @work_order.reload.status
    assert_equal "Installation tested and handed over.", @work_order.completion_note

    another_work_order = create_work_order
    post "#{work_orders_path}/#{another_work_order.id}/cancel",
      headers: headers,
      as: :json

    assert_response :success
    assert_equal "cancelled", another_work_order.reload.status
  end

  test "vendor token cannot access another business work orders" do
    other_vendor = create_vendor("Other Work Orders Vendor")
    other_vendor.vendor_memberships.create!(user: @owner, role: "owner")
    other_vendor.vendor_memberships.create!(user: create_user("other-owner"), role: "owner")

    headers = vendor_headers(@owner)

    get "/api/v1/marketplace/vendor_businesses/#{other_vendor.id}/work_orders",
      headers: headers,
      as: :json

    assert_response :forbidden

    post "/api/v1/marketplace/vendor_businesses/#{other_vendor.id}/work_orders/#{@work_order.id}/start",
      headers: headers,
      as: :json

    assert_response :forbidden
    assert_equal "scheduled", @work_order.reload.status
  end

  test "management workspace token cannot access vendor work orders" do
    token = access_token(@owner)

    get work_orders_path, headers: bearer_headers(token), as: :json

    assert_response :forbidden
  end

  test "requires authentication" do
    get work_orders_path, as: :json

    assert_response :unauthorized
  end

  private

  def create_user(prefix)
    User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize,
      last_name: "User",
      password: "password123",
      email_verified_at: Time.current,
      skip_initial_organization_membership: true
    )
  end

  def create_vendor(name)
    VendorBusiness.create!(
      business_name: "#{name} #{SecureRandom.hex(3)}",
      slug: "#{name.parameterize}-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: @country,
      contact_email: "#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789",
      status: "verified",
      verified_at: Time.current
    )
  end

  def create_work_order
    enquiry = @vendor.vendor_enquiries.create!(
      contact_name: "Customer",
      contact_email: "customer@example.com",
      contact_phone: "+27111222333",
      subject: "Electrical work",
      message: "Please quote for electrical work at my property."
    )

    quote = enquiry.vendor_quotes.create!(
      vendor_membership: @owner_membership,
      currency: @currency,
      amount_minor_units: 125_500,
      description: "Supply and installation",
      expires_at: 3.days.from_now
    )

    quote.send_to_customer!
    quote.decide!(decision: "accepted")
    @vendor.vendor_work_orders.find_by!(vendor_quote: quote)
  end

  def work_orders_path
    "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/work_orders"
  end

  def vendor_headers(user)
    membership = @vendor.vendor_memberships.find_by!(user: user)
    token = Rails.application.message_verifier(:authentication).generate(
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

    bearer_headers(token)
  end

  def access_token(user)
    membership = user.membership_for(@organization)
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
