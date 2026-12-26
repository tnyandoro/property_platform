require "test_helper"

class VendorReviewTest < ActiveSupport::TestCase
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: @currency)
    @organization = Organization.create!(name: "Vendor review #{SecureRandom.hex(3)}")
    @user = User.create!(email: "review-#{SecureRandom.hex(4)}@example.com", organization: @organization, password: "Password123!")
    @vendor = VendorBusiness.create!(
      business_name: "Review Vendor #{SecureRandom.hex(3)}", slug: "review-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country, contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    membership = @vendor.vendor_memberships.create!(user: @user, role: "owner")
    enquiry = VendorEnquiry.create!(
      vendor_business: @vendor, user: @user, organization: @organization,
      subject: "Electrical repair", description: "Repair required", status: "won"
    )
    quote = VendorQuote.create!(
      vendor_enquiry: enquiry, vendor_membership: membership, currency: @currency,
      amount_minor_units: 10000, description: "Repair", status: "accepted"
    )
    @work_order = VendorWorkOrder.create!(
      vendor_quote: quote, vendor_enquiry: enquiry, vendor_business: @vendor, vendor_membership: membership
    )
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
    other_vendor = VendorBusiness.create!(
      business_name: "Other #{SecureRandom.hex(3)}", slug: "other-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country, contact_email: "other-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    review = VendorReview.new(vendor_work_order: @work_order, vendor_business: other_vendor, user: @user, rating: 4)
    assert_not review.valid?

    @work_order.customer_responses.delete_all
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
