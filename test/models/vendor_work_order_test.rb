require "test_helper"

class VendorWorkOrderTest < ActiveSupport::TestCase
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: @currency
    )
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)
    @vendor = VendorBusiness.create!(
      business_name: "Work Order Vendor #{SecureRandom.hex(3)}",
      slug: "work-order-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country,
      contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @user = User.create!(
      email: "owner-#{SecureRandom.hex(4)}@example.com",
      first_name: "Vendor", last_name: "Owner", password: "password123"
    )
    @membership = @vendor.vendor_memberships.create!(user: @user, role: "owner")
    @enquiry = @vendor.vendor_enquiries.create!(
      contact_name: "Customer", contact_email: "customer@example.com",
      contact_phone: "+27111222333", subject: "Electrical work",
      message: "Please quote for electrical work at my property."
    )
    @quote = @enquiry.vendor_quotes.create!(
      vendor_membership: @membership, currency: @currency,
      amount_minor_units: 125_500, description: "Supply and installation",
      expires_at: 3.days.from_now
    )
    @quote.send_to_customer!
    @quote.decide!(decision: "accepted")
    @work_order = @vendor.vendor_work_orders.find_by!(vendor_quote: @quote)
  end

  test "creates a scheduled work order automatically when a quote is accepted" do
    assert_equal "scheduled", @work_order.status
    assert_equal @quote, @work_order.vendor_quote
    assert_equal @enquiry, @work_order.vendor_enquiry
    assert_equal @vendor, @work_order.vendor_business
    assert_equal @membership, @work_order.vendor_membership
  end

  test "starts and completes a work order" do
    @work_order.start!
    assert_equal "in_progress", @work_order.reload.status
    assert_not_nil @work_order.started_at

    @work_order.complete!(note: "Installation tested and handed over")
    assert_equal "completed", @work_order.reload.status
    assert_nil @work_order.started_at
    assert_not_nil @work_order.completed_at
    assert_equal "Installation tested and handed over", @work_order.completion_note
  end

  test "cancels a scheduled work order" do
    @work_order.cancel!

    assert_equal "cancelled", @work_order.reload.status
    assert_not_nil @work_order.cancelled_at
  end

  test "does not allow completion before work starts or repeat completion" do
    assert_raises(ActiveRecord::RecordInvalid) { @work_order.complete! }

    @work_order.start!
    @work_order.complete!
    assert_raises(ActiveRecord::RecordInvalid) { @work_order.complete! }
  end

  test "does not allow cancellation after completion" do
    @work_order.start!
    @work_order.complete!

    assert_raises(ActiveRecord::RecordInvalid) { @work_order.cancel! }
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
