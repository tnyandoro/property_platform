require "test_helper"

class VendorEnquiryNotificationDeliveryJobTest < ActiveJob::TestCase
  setup do
    ActionMailer::Base.deliveries.clear
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2),
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )
    @vendor = VendorBusiness.create!(
      business_name: "Notification Vendor #{SecureRandom.hex(3)}",
      slug: "notification-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789",
      status: "verified",
      verified_at: Time.current
    )
    @recipient = create_user("owner")
    @recipient.update!(email_verified_at: Time.current)
    @membership = @vendor.vendor_memberships.create!(user: @recipient, role: "owner")
    @enquiry = @vendor.vendor_enquiries.create!(
      contact_name: "Alex Customer",
      contact_email: "alex@example.com",
      contact_phone: "+27111222333",
      subject: "Electrical inspection",
      message: "Please contact me to arrange an electrical inspection."
    )
    @notification = VendorEnquiryNotification.find_by!(
      vendor_enquiry: @enquiry,
      vendor_membership: @membership
    )
    clear_enqueued_jobs
  end

  test "delivers a verified vendor member notification and records delivery" do
    VendorEnquiryNotificationDeliveryJob.perform_now(@notification.id)

    @notification.reload
    assert_equal "delivered", @notification.email_delivery_status
    assert_not_nil @notification.email_delivered_at
    assert_equal 1, ActionMailer::Base.deliveries.size
    email = ActionMailer::Base.deliveries.last
    assert_equal [ @recipient.email ], email.to
    assert_equal "New vendor enquiry: Electrical inspection", email.subject
    assert_equal "vendor-enquiry-notification/#{@notification.id}", email["X-Resend-Idempotency-Key"].value
    assert_includes email.body.decoded, "Alex Customer"
    assert_includes email.body.decoded, "alex@example.com"
  end

  test "does not send a duplicate when the delivery job runs again" do
    2.times { VendorEnquiryNotificationDeliveryJob.perform_now(@notification.id) }

    assert_equal "delivered", @notification.reload.email_delivery_status
    assert_equal 1, ActionMailer::Base.deliveries.size
  end

  test "skips delivery when the recipient disables enquiry email notifications" do
    @membership.update!(email_enquiry_notifications: false)

    VendorEnquiryNotificationDeliveryJob.perform_now(@notification.id)

    assert_equal "skipped", @notification.reload.email_delivery_status
    assert_empty ActionMailer::Base.deliveries
  end

  test "skips delivery when the recipient email is not verified" do
    @recipient.update!(email_verified_at: nil)

    VendorEnquiryNotificationDeliveryJob.perform_now(@notification.id)

    assert_equal "skipped", @notification.reload.email_delivery_status
    assert_empty ActionMailer::Base.deliveries
  end

  test "skips delivery when the vendor membership is no longer active" do
    backup_owner = create_user("backup-owner")
    @vendor.vendor_memberships.create!(user: backup_owner, role: "owner")
    @membership.update!(status: "suspended")

    VendorEnquiryNotificationDeliveryJob.perform_now(@notification.id)

    assert_equal "skipped", @notification.reload.email_delivery_status
    assert_empty ActionMailer::Base.deliveries
  end

  private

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
