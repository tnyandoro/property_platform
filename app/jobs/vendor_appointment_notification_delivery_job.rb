class VendorAppointmentNotificationDeliveryJob < ApplicationJob
  queue_as :mailers

  retry_on ResendDeliveryMethod::TransientDeliveryError, wait: 30.seconds, attempts: 3 do |job, error|
    VendorAppointmentNotification.where(id: job.arguments.first).update_all(
      email_delivery_status: "failed",
      email_delivery_error: error.message.to_s.truncate(1000),
      updated_at: Time.current
    )
  end

  def perform(notification_id)
    notification = VendorAppointmentNotification.includes(vendor_appointment: :vendor_business).find(notification_id)
    notification.with_lock do
      notification.reload
      return if %w[delivered skipped].include?(notification.email_delivery_status)

      if notification.event_type.start_with?("reminder_")
        appointment = notification.vendor_appointment
        unless appointment.status == "confirmed" && notification.reminder_for.present? && appointment.starts_at == notification.reminder_for
          notification.update!(email_delivery_status: "skipped", email_delivery_error: nil)
          return
        end
      end

      if notification.recipient_type == "vendor"
        membership = notification.vendor_appointment.vendor_business.vendor_memberships.active
          .joins(:user).find_by(users: { email: notification.recipient_email })
        unless membership&.user&.email_verified_at.present? && membership.email_appointment_notifications? && membership.email_appointment_notifications?
          notification.update!(email_delivery_status: "skipped", email_delivery_error: nil)
          return
        end
      end

      if Rails.env.production? && !(ActionMailer::Base.perform_deliveries && ActionMailer::Base.delivery_method == :resend)
        notification.update!(email_delivery_status: "failed", email_delivery_error: "Resend email delivery is not configured")
        return
      end

      VendorAppointmentNotificationMailer.with(notification: notification).notification.deliver_now
      notification.update!(email_delivery_status: "delivered", email_delivered_at: Time.current, email_delivery_error: nil)
    end
  rescue ResendDeliveryMethod::PermanentDeliveryError => error
    notification&.update!(email_delivery_status: "failed", email_delivery_error: error.message.to_s.truncate(1000))
  rescue ResendDeliveryMethod::TransientDeliveryError => error
    notification&.update!(email_delivery_status: "pending", email_delivery_error: error.message.to_s.truncate(1000))
    raise
  end
end
