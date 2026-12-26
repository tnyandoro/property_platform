require "test_helper"

class VendorQuoteTest < ActiveSupport::TestCase
  setup do
    @currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    @country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: @currency
    )
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)
    @vendor = VendorBusiness.create!(
      business_name: "Quote Vendor #{SecureRandom.hex(3)}",
      slug: "quote-vendor-#{SecureRandom.hex(4)}",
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
  end

  test "creates a valid draft quote" do
    quote = @enquiry.vendor_quotes.create!(
      vendor_membership: @membership, currency: @currency,
      amount_minor_units: 125_500, description: "Supply and installation"
    )

    assert_equal "draft", quote.status
    assert_equal 125_500, quote.amount_minor_units
  end

  test "sends a draft quote and updates the enquiry status" do
    quote = build_quote(expires_at: 3.days.from_now)

    quote.send_to_customer!

    assert_equal "sent", quote.status
    assert_not_nil quote.sent_at
    assert_equal "quoted", @enquiry.reload.status
  end

  test "does not send a quote without a future expiry" do
    quote = build_quote(expires_at: 1.hour.ago)

    assert_raises(ActiveRecord::RecordInvalid) { quote.send_to_customer! }
    assert_equal "draft", quote.reload.status
  end

  test "withdraws a sent quote and returns an enquiry to in progress" do
    quote = build_quote(expires_at: 3.days.from_now)
    quote.send_to_customer!

    assert quote.withdraw!
    assert_equal "withdrawn", quote.reload.status
    assert_equal "in_progress", @enquiry.reload.status
  end

  test "does not withdraw a draft or an already decided quote" do
    draft = build_quote(expires_at: 3.days.from_now)
    assert_raises(ActiveRecord::RecordInvalid) { draft.withdraw! }

    decided = build_quote(expires_at: 3.days.from_now)
    decided.send_to_customer!
    decided.decide!(decision: "accepted")
    assert_raises(ActiveRecord::RecordInvalid) { decided.withdraw! }
  end

  test "keeps enquiry quoted when another sent quote remains" do
    first = build_quote(expires_at: 3.days.from_now)
    second = build_quote(expires_at: 4.days.from_now)
    first.send_to_customer!
    second.send_to_customer!

    first.withdraw!

    assert_equal "quoted", @enquiry.reload.status
    assert_equal "sent", second.reload.status
  end

  test "accepts or rejects a sent quote and records the response" do
    quote = build_quote(expires_at: 3.days.from_now)
    quote.send_to_customer!

    quote.decide!(decision: "accepted", note: "Approved")

    assert_equal "accepted", quote.status
    assert_not_nil quote.responded_at
    assert_equal "Approved", quote.response_note
    assert_equal "won", @enquiry.reload.status
  end

  test "generates a response token scoped to the quote and its expiry" do
    quote = build_quote(expires_at: 3.days.from_now)

    payload = Rails.application.message_verifier(:vendor_quote_response).verified(
      quote.response_token, purpose: :vendor_quote_response
    )

    assert_equal quote.id, payload.fetch("quote_id")
  end

  test "expires a sent quote after its deadline" do
    quote = build_quote(expires_at: 1.hour.from_now)
    quote.send_to_customer!
    travel 2.hours

    assert quote.expire!
    assert_equal "expired", quote.reload.status
  end

  test "rejects a membership from another vendor" do
    other_user = User.create!(
      email: "other-#{SecureRandom.hex(4)}@example.com",
      first_name: "Other", last_name: "Owner", password: "password123"
    )
    other = VendorBusiness.create!(
      business_name: "Other Vendor #{SecureRandom.hex(3)}",
      slug: "other-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @country,
      contact_email: "other-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    membership = other.vendor_memberships.create!(user: other_user, role: "owner")
    quote = @enquiry.vendor_quotes.new(
      vendor_membership: membership, currency: @currency,
      amount_minor_units: 1000, description: "Work"
    )

    assert_not quote.valid?
    assert quote.errors[:vendor_membership].any?
  end

  private

  def build_quote(expires_at:)
    @enquiry.vendor_quotes.create!(
      vendor_membership: @membership, currency: @currency,
      amount_minor_units: 125_500, description: "Supply and installation",
      expires_at: expires_at
    )
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
