class TenantNotificationDeliveryJob < ApplicationJob
  retry_on StandardError, wait: 30.seconds, attempts: 3 do |job, error|
    TenantNotification.where(id: job.arguments.first).update_all(
      email_delivery_status: "failed",
      email_delivery_error: error.message.to_s.truncate(1000),
      updated_at: Time.current
    )
  end

  def perform(notification_id)
    notification = TenantNotification.includes(tenant_profile: :party_account).find(notification_id)
    return if notification.email_delivery_status == "delivered"

    recipient = notification.tenant_profile.user
    unless recipient&.email_verified_at.present? && recipient.email.present?
      notification.update_columns(email_delivery_status: "skipped", updated_at: Time.current)
      return
    end

    TenantNotificationMailer.with(notification: notification).notification.deliver_now
    notification.update_columns(
      email_delivery_status: "delivered",
      email_delivered_at: Time.current,
      email_delivery_error: nil,
      updated_at: Time.current
    )
  rescue StandardError => error
    notification&.update_columns(
      email_delivery_status: "pending",
      email_delivery_error: error.message.to_s.truncate(1000),
      updated_at: Time.current
    )
    raise
  end
end
