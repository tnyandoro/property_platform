class VendorEnquiryNotification < ApplicationRecord
  DELIVERY_STATUSES = %w[not_requested pending delivered failed skipped].freeze

  belongs_to :vendor_enquiry
  belongs_to :vendor_membership

  validates :email_delivery_status, inclusion: { in: DELIVERY_STATUSES }
  validates :vendor_membership_id, uniqueness: { scope: :vendor_enquiry_id }
  validate :recipient_must_belong_to_enquiry_vendor

  after_create_commit :enqueue_email_delivery

  private

  def recipient_must_belong_to_enquiry_vendor
    return if vendor_enquiry.blank? || vendor_membership.blank?
    return if vendor_membership.vendor_business_id == vendor_enquiry.vendor_business_id

    errors.add(:vendor_membership, "must belong to the enquiry's vendor")
  end

  def enqueue_email_delivery
    update_columns(email_delivery_status: "pending", updated_at: Time.current)
    VendorEnquiryNotificationDeliveryJob.perform_later(id)
  rescue StandardError => error
    update_columns(
      email_delivery_status: "failed",
      email_delivery_error: error.message.to_s.truncate(1000),
      updated_at: Time.current
    )
    Rails.logger.error("Vendor enquiry notification could not be queued: #{error.class}: #{error.message}")
  end
end
