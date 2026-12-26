require "test_helper"

class MarketplaceCustomerVendorReviewsTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: @currency)
    @organization = Organization.create!(name: "Customer reviews #{SecureRandom.hex(3)}")
    @customer = User.create!(email: "customer-#{SecureRandom.hex(4)}@example.com", organization: @organization, password: "Password123!")
    @vendor = VendorBusiness.create!(
      business_name: "Customer review vendor #{SecureRandom.hex(3)}", slug: "customer-review-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country, contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    membership = @vendor.vendor_memberships.create!(user: @customer, role: "owner")
    enquiry = VendorEnquiry.create!(
      vendor_business: @vendor, user: @customer, organization: @organization,
      subject: "Electrical repair", description: "Repair required", status: "won"
    )
    quote = VendorQuote.create!(
      vendor_enquiry: enquiry, vendor_membership: membership, currency: @currency,
      amount_minor_units: 10000, description: "Repair", status: "accepted"
    )
    @work_order = VendorWorkOrder.create!(
      vendor_quote: quote, vendor_enquiry: enquiry, vendor_business: @vendor, vendor_membership: membership
    )
    @work_order.customer_responses.create!(user: @customer, response_type: "confirmed")
  end

  test "customer can review a confirmed work order" do
    post "/api/v1/marketplace/customer/work_orders/#{@work_order.id}/review",
      params: { review: { rating: 5, comment: "Excellent work" } },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :created
    assert_equal 5, response.parsed_body.dig("data", "rating")
    assert_equal "Excellent work", response.parsed_body.dig("data", "comment")
  end

  test "requires a rating and valid range" do
    post "/api/v1/marketplace/customer/work_orders/#{@work_order.id}/review",
      params: { review: { comment: "No rating" } },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :unprocessable_entity

    post "/api/v1/marketplace/customer/work_orders/#{@work_order.id}/review",
      params: { review: { rating: 8 } },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :unprocessable_entity
  end

  test "prevents duplicate reviews" do
    params = { review: { rating: 4 } }
    2.times do |index|
      post "/api/v1/marketplace/customer/work_orders/#{@work_order.id}/review",
        params: params, headers: bearer_headers(access_token(@customer)), as: :json
      assert_equal(index.zero? ? 201 : 409, response.status)
    end
  end

  test "does not allow another customer to review this work order" do
    other = User.create!(email: "other-#{SecureRandom.hex(4)}@example.com", organization: @organization, password: "Password123!")
    post "/api/v1/marketplace/customer/work_orders/#{@work_order.id}/review",
      params: { review: { rating: 5 } },
      headers: bearer_headers(access_token(other)), as: :json
    assert_response :not_found
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
