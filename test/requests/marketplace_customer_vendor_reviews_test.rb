require "test_helper"

class MarketplaceCustomerVendorReviewsTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: @currency
    )
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)
    @organization = Organization.create!(name: "Customer reviews #{SecureRandom.hex(3)}")
    @customer = create_user(@organization, "customer")
    @vendor = VendorBusiness.create!(
      business_name: "Review Vendor #{SecureRandom.hex(3)}",
      slug: "review-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country,
      contact_email: "review-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @vendor_membership = @vendor.vendor_memberships.create!(user: @customer, role: "owner")
  end

  test "customer can review a confirmed work order and sees the review in tracking" do
    work_order = create_work_order(user: @customer)
    work_order.start!
    work_order.complete!
    work_order.customer_responses.create!(user: @customer, response_type: "confirmed")

    post review_path(work_order),
      params: { review: { rating: 5, comment: "Excellent work" } },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :created
    assert_equal 5, response.parsed_body.dig("data", "rating")

    get "/api/v1/marketplace/customer/work_orders",
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :success
    assert_equal 5, response.parsed_body.dig("data", 0, "review", "rating")
    assert_equal "Excellent work", response.parsed_body.dig("data", 0, "review", "comment")
  end

  test "requires a rating between one and five" do
    work_order = confirmed_work_order
    post review_path(work_order), params: { review: { comment: "No rating" } },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :unprocessable_entity

    post review_path(work_order), params: { review: { rating: 8 } },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :unprocessable_entity
  end

  test "prevents duplicate reviews for one work order" do
    work_order = confirmed_work_order
    2.times do |index|
      post review_path(work_order), params: { review: { rating: 4 } },
        headers: bearer_headers(access_token(@customer)), as: :json
      assert_equal(index.zero? ? 201 : 409, response.status)
    end
  end

  test "requires the customer to confirm completion first" do
    work_order = create_work_order(user: @customer)
    work_order.start!
    work_order.complete!
    post review_path(work_order), params: { review: { rating: 5 } },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :conflict
  end

  test "does not allow another customer to review a work order" do
    work_order = confirmed_work_order
    other_organization = Organization.create!(name: "Unrelated customer #{SecureRandom.hex(3)}")
    other = create_user(other_organization, "other")
    post review_path(work_order), params: { review: { rating: 5 } },
      headers: bearer_headers(access_token(other)), as: :json
    assert_response :not_found
  end

  private

  def confirmed_work_order
    work_order = create_work_order(user: @customer)
    work_order.start!
    work_order.complete!
    work_order.customer_responses.create!(user: @customer, response_type: "confirmed")
    work_order
  end

  def review_path(work_order)
    "/api/v1/marketplace/customer/work_orders/#{work_order.id}/review"
  end

  def create_user(organization, prefix)
    user = User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize, last_name: "Customer",
      password: "password123", email_verified_at: Time.current,
      skip_initial_organization_membership: true
    )
    organization.organization_memberships.create!(user: user, role: "member", status: "active")
    user
  end

  def create_work_order(user:)
    enquiry = @vendor.vendor_enquiries.create!(
      user: user, organization: @organization,
      contact_name: "Customer", contact_email: user.email, contact_phone: "+27111222333",
      subject: "Electrical work", message: "Please quote for electrical work."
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
        token_id: SecureRandom.uuid, issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i, user_id: user.id,
        organization_id: membership&.organization_id, membership_id: membership&.id,
        workspace: "management"
      },
      purpose: :access_token, expires_in: 24.hours
    )
  end

  def bearer_headers(token)
    { "Authorization" => "Bearer #{token}" }
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
