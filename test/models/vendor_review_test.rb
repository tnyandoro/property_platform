require "test_helper"

class VendorReviewTest < ActiveSupport::TestCase
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: @currency)
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)
    @organization = Organization.create!(name: "Vendor review #{SecureRandom.hex(3)}")
    @user = User.create!(
      email: "review-#{SecureRandom.hex(4)}@example.com", first_name: "Review", last_name: "Customer",
      password: "password123", email_verified_at: Time.current, skip_initial_organization_membership: true
    )
    @organization.organization_memberships.create!(user: @user, role: "member", status: "active")
    @vendor = VendorBusiness.create!(
      business_name: "Review Vendor #{SecureRandom.hex(3)}", slug: "review-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country, contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    membership = @vendor.vendor_memberships.create!(user: @user, role: "owner")
    enquiry = @vendor.vendor_enquiries.create!(
      user: @user, organization: @organization, contact_name: "Customer", contact_email: @user.email,
      contact_phone: "+27111222333", subject: "Electrical work", message: "Please quote for electrical work."
    )
    quote = enquiry.vendor_quotes.create!(
      vendor_membership: membership, currency: @currency, amount_minor_units: 10000,
      description: "Repair", expires_at: 3.days.from_now
    )
    quote.send_to_customer!
    quote.decide!(decision: "accepted")
    @work_order = VendorWorkOrder.find_by!(vendor_quote: quote)
    @work_order.customer_responses.create!(user: @user, response_type: "confirmed")
  end

  test "accepts a rating from one to five" do
    review = VendorReview.new(vendor_work_order: @work_order, vendor_business: @vendor, user: @user, rating: 5)
    assert review.valid?
  end

  test "rejects ratings outside one to five" do
    [ 0, 6 ].each do |rating|
      review = VendorReview.new(vendor_work_order: @work_order, vendor_business: @vendor, user: @user, rating: rating)
      assert_not review.valid?
    end
  end

  test "requires a matching vendor and customer confirmation" do
    review = VendorReview.new(vendor_work_order: @work_order, vendor_business: @vendor, user: @user, rating: 4)
    review.vendor_business_id = SecureRandom.uuid
    assert_not review.valid?

    @work_order.customer_responses.first.destroy!
    review.vendor_business = @vendor
    assert_not review.valid?
  end

  test "allows only one review per work order" do
    attrs = { vendor_work_order: @work_order, vendor_business: @vendor, user: @user, rating: 5 }
    VendorReview.create!(attrs)
    duplicate = VendorReview.new(attrs)
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:vendor_work_order_id], "has already been taken"
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
