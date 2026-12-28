class VendorAppointmentRemindersJob < ApplicationJob
  queue_as :default

  REMINDER_WINDOWS = {
    "reminder_24_hours" => 24.hours,
    "reminder_1_hour" => 1.hour
  }.freeze

  def perform(now = Time.current)
    REMINDER_WINDOWS.each do |event_type, interval|
      lower_bound = now + interval - 15.minutes
      upper_bound = now + interval + 15.minutes

      VendorAppointment.where(status: "confirmed", starts_at: lower_bound..upper_bound).find_each do |appointment|
        create_reminders(appointment, event_type)
      end
    end
  end

  private

  def create_reminders(appointment, event_type)
    appointment.with_lock do
      appointment.reload
      return unless appointment.status == "confirmed"

      reminder_for = appointment.starts_at
      recipients = [ [ "customer", appointment.customer_email, appointment.customer_name ] ]
      appointment.vendor_business.vendor_memberships.active.where(role: %w[owner manager]).includes(:user).find_each do |membership|
        user = membership.user
        next if user.blank? || user.email.blank?

        name = [ user.first_name, user.last_name ].compact.join(" ").presence || user.email
        recipients << [ "vendor", user.email, name ]
      end

      recipients.each do |recipient_type, email, name|
        appointment.vendor_appointment_notifications.create_or_find_by!(
          event_type: event_type,
          recipient_type: recipient_type,
          recipient_email: email,
          reminder_for: reminder_for
        ) do |notification|
          notification.recipient_name = name
        end
      end
    end
  rescue StandardError => error
    Rails.logger.error("Appointment reminders could not be created for #{appointment.id}: #{error.class}: #{error.message}")
  end
end
