require "test_helper"

class VendorAppointmentNotificationDeliveryJobTest < ActiveJob::TestCase
  setup do
    ActionMailer::Base.deliveries.clear
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: currency)
    organization = Organization.create!(name: "Appointment notification #{SecureRandom.hex(3)}")
    @recipient = organization.users.create!(
      email: "owner-#{SecureRandom.hex(4)}@example.com",
      first_name: "Vendor", last_name: "Owner", password: "password123",
      email_verified_at: Time.current, organization_role: "member"
    )
    @vendor = VendorBusiness.create!(
      business_name: "Notification Vendor #{SecureRandom.hex(3)}",
      slug: "notification-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @vendor.vendor_memberships.create!(user: @recipient, role: "owner")
    backup_owner = organization.users.create!(
      email: "backup-owner-#{SecureRandom.hex(4)}@example.com",
      first_name: "Backup", last_name: "Owner", password: "password123",
      email_verified_at: Time.current, organization_role: "member"
    )
    @vendor.vendor_memberships.create!(user: backup_owner, role: "owner")
    date = 3.days.from_now.to_date
    @vendor.vendor_availability_rules.create!(weekday: date.wday, starts_at: "09:00", ends_at: "17:00")
    @appointment = @vendor.vendor_appointments.create!(
      customer_name: "Alex Customer", customer_email: "alex@example.com",
      customer_phone: "+27111222333", subject: "Electrical inspection",
      message: "Please inspect the installation.",
      starts_at: Time.zone.parse("#{date} 10:00").iso8601, duration_minutes: 60
    )
    @notification = @appointment.vendor_appointment_notifications.find_by!(
      event_type: "requested", recipient_email: @recipient.email
    )
  end

  test "delivers a vendor notification and records delivery exactly once" do
    2.times { VendorAppointmentNotificationDeliveryJob.perform_now(@notification.id) }

    assert_equal "delivered", @notification.reload.email_delivery_status
    assert_not_nil @notification.email_delivered_at
    assert_equal 1, ActionMailer::Base.deliveries.size
    email = ActionMailer::Base.deliveries.sole
    assert_equal [@recipient.email], email.to
    assert_equal "vendor-appointment-notification/#{@notification.id}", email["X-Resend-Idempotency-Key"].value
    assert_includes email.body.decoded, "Alex Customer"
    assert_includes email.body.decoded, "alex@example.com"
  end

  test "skips vendor delivery when appointment email notifications are disabled" do
    @recipient.vendor_memberships.find_by!(vendor_business: @vendor)
      .update!(email_appointment_notifications: false)

    VendorAppointmentNotificationDeliveryJob.perform_now(@notification.id)

    assert_equal "skipped", @notification.reload.email_delivery_status
    assert_empty ActionMailer::Base.deliveries
  end

  test "skips vendor delivery when appointment email notifications are disabled" do
    @recipient.vendor_memberships.find_by!(vendor_business: @vendor)
      .update!(email_appointment_notifications: false)

    VendorAppointmentNotificationDeliveryJob.perform_now(@notification.id)

    assert_equal "skipped", @notification.reload.email_delivery_status
    assert_empty ActionMailer::Base.deliveries
  end

  test "skips vendor delivery when the membership is no longer active" do
    @recipient.vendor_memberships.find_by!(vendor_business: @vendor).update!(status: "suspended")

    VendorAppointmentNotificationDeliveryJob.perform_now(@notification.id)

    assert_equal "skipped", @notification.reload.email_delivery_status
    assert_empty ActionMailer::Base.deliveries
  end


  test "delivers a vendor notification when a customer requests a reschedule" do
    @appointment.respond!(decision: "confirmed")
    @appointment.request_reschedule!(starts_at: @appointment.starts_at + 3.hours, duration_minutes: 90)
    notification = @appointment.vendor_appointment_notifications.find_by!(
      event_type: "reschedule_requested", recipient_email: @recipient.email
    )

    VendorAppointmentNotificationDeliveryJob.perform_now(notification.id)

    assert_equal "delivered", notification.reload.email_delivery_status
    email = ActionMailer::Base.deliveries.sole
    assert_includes email.body.decoded, "requested a change"
    assert_includes email.body.decoded, "Proposed duration: 90 minutes"
  end

  test "notifies the customer when a reschedule is accepted" do
    @appointment.respond!(decision: "confirmed")
    @appointment.request_reschedule!(starts_at: @appointment.starts_at + 3.hours, duration_minutes: 90)
    @appointment.respond_to_reschedule!(decision: "accepted")
    notification = @appointment.vendor_appointment_notifications.find_by!(
      event_type: "reschedule_accepted", recipient_email: "alex@example.com"
    )

    VendorAppointmentNotificationDeliveryJob.perform_now(notification.id)

    assert_equal "delivered", notification.reload.email_delivery_status
    assert_includes ActionMailer::Base.deliveries.sole.body.decoded, "accepted your appointment rescheduling request"
  end

  test "notifies the customer when a reschedule is declined and preserves the original booking" do
    original_start = @appointment.starts_at
    @appointment.respond!(decision: "confirmed")
    @appointment.request_reschedule!(starts_at: original_start + 3.hours, duration_minutes: 90)
    @appointment.respond_to_reschedule!(decision: "declined")
    notification = @appointment.vendor_appointment_notifications.find_by!(
      event_type: "reschedule_declined", recipient_email: "alex@example.com"
    )

    VendorAppointmentNotificationDeliveryJob.perform_now(notification.id)

    assert_equal original_start, @appointment.reload.starts_at
    assert_equal "delivered", notification.reload.email_delivery_status
    assert_includes ActionMailer::Base.deliveries.sole.body.decoded, "original booking remains in place"
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
