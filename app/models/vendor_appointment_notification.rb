class VendorAppointmentNotification < ApplicationRecord
  belongs_to :vendor_appointment

  EVENT_TYPES = %w[requested confirmed declined cancelled reschedule_requested reschedule_accepted reschedule_declined reminder_24_hours reminder_1_hour customer_feedback_received vendor_feedback_responded customer_cancelled].freeze
  RECIPIENT_TYPES = %w[vendor customer].freeze
  DELIVERY_STATUSES = %w[pending delivered failed skipped].freeze

  validates :event_type, inclusion: { in: EVENT_TYPES }
  validates :recipient_type, inclusion: { in: RECIPIENT_TYPES }
  validates :email_delivery_status, inclusion: { in: DELIVERY_STATUSES }
  validates :recipient_email, length: { maximum: 254 }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :recipient_name, length: { maximum: 120 }

  after_create_commit :enqueue_delivery

  private

  def enqueue_delivery
    VendorAppointmentNotificationDeliveryJob.perform_later(id)
  rescue StandardError => error
    update_columns(email_delivery_status: "failed", email_delivery_error: error.message.to_s.truncate(1000), updated_at: Time.current)
    Rails.logger.error("Vendor appointment notification could not be queued: #{error.class}: #{error.message}")
  end
end
