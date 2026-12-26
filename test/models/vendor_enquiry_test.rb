require "test_helper"

class VendorEnquiryTest < ActiveSupport::TestCase
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2),
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )
    @vendor = VendorBusiness.create!(
      business_name: "Verified Vendor #{SecureRandom.hex(3)}",
      slug: "verified-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      status: "verified",
      verified_at: Time.current
    )
    @category = ServiceCategory.create!(
      name: "Electrical #{SecureRandom.hex(3)}",
      slug: "electrical-#{SecureRandom.hex(4)}",
      position: 1
    )
    @vendor.vendor_service_categories.create!(service_category: @category)
  end

  test "creates a marketplace enquiry with contact details" do
    enquiry = @vendor.vendor_enquiries.create!(valid_attributes)

    assert_equal "new", enquiry.status
    assert_equal "marketplace", enquiry.source
    assert_nil enquiry.user
    assert_equal @category, enquiry.service_category
  end

  test "notifies active vendor owners and managers but not staff" do
    owner = create_user("owner")
    manager = create_user("manager")
    staff = create_user("staff")
    @vendor.vendor_memberships.create!(user: owner, role: "owner")
    @vendor.vendor_memberships.create!(user: manager, role: "manager")
    @vendor.vendor_memberships.create!(user: staff, role: "staff")

    enquiry = @vendor.vendor_enquiries.create!(valid_attributes)

    recipients = enquiry.vendor_enquiry_notifications.includes(:vendor_membership)
      .map { |notification| notification.vendor_membership.user }
    assert_equal [ owner, manager ].sort_by(&:id), recipients.sort_by(&:id)
    assert_equal 2, enquiry.vendor_enquiry_notifications.count
  end

  test "rejects enquiries to vendors that are not verified" do
    @vendor.update!(status: "pending", verified_at: nil)
    enquiry = @vendor.vendor_enquiries.new(valid_attributes)

    assert_not enquiry.valid?
    assert enquiry.errors[:vendor_business].any?
  end

  test "rejects categories the vendor does not offer" do
    other = ServiceCategory.create!(
      name: "Plumbing #{SecureRandom.hex(3)}",
      slug: "plumbing-#{SecureRandom.hex(4)}",
      position: 2
    )
    enquiry = @vendor.vendor_enquiries.new(valid_attributes.merge(service_category: other))

    assert_not enquiry.valid?
    assert enquiry.errors[:service_category].any?
  end

  test "rejects unsupported lead statuses" do
    enquiry = @vendor.vendor_enquiries.new(valid_attributes.merge(status: "approved"))

    assert_not enquiry.valid?
    assert enquiry.errors[:status].any?
  end

  test "requires a valid email and a useful message" do
    enquiry = @vendor.vendor_enquiries.new(valid_attributes.merge(contact_email: "invalid", message: "short"))

    assert_not enquiry.valid?
    assert enquiry.errors[:contact_email].any?
    assert enquiry.errors[:message].any?
  end

  private

  def valid_attributes
    {
      service_category: @category,
      contact_name: "Alex Customer",
      contact_email: "alex@example.com",
      contact_phone: "+27111222333",
      subject: "Electrical inspection request",
      message: "Please contact me to arrange an electrical inspection."
    }
  end

  def create_user(prefix)
    User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize,
      last_name: "Tester",
      password: "password123"
    )
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
