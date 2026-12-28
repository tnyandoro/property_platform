class VendorEnquiryNotificationDeliveryJob < ApplicationJob
  queue_as :mailers

  retry_on ResendDeliveryMethod::TransientDeliveryError, wait: 30.seconds, attempts: 3 do |job, error|
    VendorEnquiryNotification.where(id: job.arguments.first).update_all(
      email_delivery_status: "failed",
      email_delivery_error: error.message.to_s.truncate(1000),
      updated_at: Time.current
    )
  end

  def perform(notification_id)
    notification = VendorEnquiryNotification.includes(vendor_membership: :user, vendor_enquiry: :vendor_business).find(notification_id)

    notification.with_lock do
      notification.reload
      return if %w[delivered skipped].include?(notification.email_delivery_status)

      recipient = notification.vendor_membership.user
      unless notification.vendor_membership.active? && notification.vendor_membership.email_enquiry_notifications? && recipient&.email_verified_at.present? && recipient.email.present?
        notification.update!(email_delivery_status: "skipped", email_delivery_error: nil)
        return
      end

      if production_environment? && !resend_delivery_configured?
        notification.update!(
          email_delivery_status: "failed",
          email_delivery_error: "Resend email delivery is not configured"
        )
        return
      end

      VendorEnquiryNotificationMailer.with(notification: notification).notification.deliver_now
      notification.update!(
        email_delivery_status: "delivered",
        email_delivered_at: Time.current,
        email_delivery_error: nil
      )
    end
  rescue ResendDeliveryMethod::PermanentDeliveryError => error
    notification&.update!(email_delivery_status: "failed", email_delivery_error: error.message.to_s.truncate(1000))
  rescue ResendDeliveryMethod::TransientDeliveryError => error
    notification&.update!(email_delivery_status: "pending", email_delivery_error: error.message.to_s.truncate(1000))
    raise
  end

  private

  def production_environment?
    Rails.env.production?
  end

  def resend_delivery_configured?
    ActionMailer::Base.perform_deliveries && ActionMailer::Base.delivery_method == :resend
  end
end
