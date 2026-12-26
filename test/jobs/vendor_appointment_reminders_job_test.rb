require "test_helper"

class VendorAppointmentRemindersJobTest < ActiveJob::TestCase
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: currency)
    organization = Organization.create!(name: "Reminder Vendor #{SecureRandom.hex(3)}")
    @owner = organization.users.create!(
      email: "owner-#{SecureRandom.hex(4)}@example.com",
      first_name: "Vendor", last_name: "Owner", password: "password123",
      email_verified_at: Time.current, organization_role: "member"
    )
    @vendor = VendorBusiness.create!(
      business_name: "Reminder Vendor #{SecureRandom.hex(3)}",
      slug: "reminder-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: "vendor-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @vendor.vendor_memberships.create!(user: @owner, role: "owner")
    date = 3.days.from_now.to_date
    @vendor.vendor_availability_rules.create!(weekday: date.wday, starts_at: "09:00", ends_at: "17:00")
    @appointment = @vendor.vendor_appointments.create!(
      customer_name: "Alex Customer", customer_email: "alex@example.com",
      customer_phone: "+27111222333", subject: "Electrical inspection",
      starts_at: Time.zone.parse("#{date} 10:00").iso8601, duration_minutes: 60
    )
    @appointment.update_columns(status: "confirmed", starts_at: 24.hours.from_now, updated_at: Time.current)
  end

  test "creates one 24-hour reminder for the customer and active vendor owner" do
    run_at = @appointment.starts_at - 24.hours

    VendorAppointmentRemindersJob.perform_now(run_at)

    reminders = @appointment.vendor_appointment_notifications.where(event_type: "reminder_24_hours")
    assert_equal 2, reminders.count
    assert_equal %w[customer vendor], reminders.order(:recipient_type).pluck(:recipient_type)
    assert reminders.all? { |reminder| reminder.reminder_for == @appointment.starts_at }
  end

  test "repeated scheduler runs do not create duplicate reminders" do
    run_at = @appointment.starts_at - 24.hours

    2.times { VendorAppointmentRemindersJob.perform_now(run_at) }

    assert_equal 2, @appointment.vendor_appointment_notifications.where(event_type: "reminder_24_hours").count
  end

  test "does not create reminders for cancelled appointments" do
    @appointment.update_columns(status: "cancelled")

    VendorAppointmentRemindersJob.perform_now(@appointment.starts_at - 24.hours)

    assert_not @appointment.vendor_appointment_notifications.where(event_type: "reminder_24_hours").exists?
  end

  test "creates one-hour reminders in their own idempotency window" do
    run_at = @appointment.starts_at - 1.hour

    VendorAppointmentRemindersJob.perform_now(run_at)

    assert_equal 2, @appointment.vendor_appointment_notifications.where(event_type: "reminder_1_hour").count
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
