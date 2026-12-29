class VendorWorkOrder < ApplicationRecord
  include VendorBusinessActivityGuard
  belongs_to :vendor_quote
  belongs_to :vendor_enquiry
  belongs_to :vendor_business
  belongs_to :vendor_membership
  has_many :customer_responses, class_name: "VendorWorkOrderCustomerResponse", dependent: :restrict_with_exception
  has_one :vendor_review, dependent: :restrict_with_exception

  STATUSES = %w[scheduled in_progress completed cancelled].freeze

  validates :status, inclusion: { in: STATUSES }
  validates :completion_note, length: { maximum: 2_000 }, allow_nil: true
  validates :vendor_quote_id, uniqueness: true
  validate :associations_must_match_quote

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def start!
    transition_to!("in_progress", started_at: Time.current)
  end

  def complete!(note: nil)
    raise ActiveRecord::RecordInvalid, self unless status == "in_progress"

    update!(status: "completed", started_at: nil, completed_at: Time.current, completion_note: note)
  end

  def cancel!
    raise ActiveRecord::RecordInvalid, self if %w[completed cancelled].include?(status)

    update!(status: "cancelled", started_at: nil, cancelled_at: Time.current)
  end

  private

  def transition_to!(next_status, attributes = {})
    raise ActiveRecord::RecordInvalid, self unless status == "scheduled"

    update!(attributes.merge(status: next_status))
  end

  def associations_must_match_quote
    return if vendor_quote.blank? || vendor_enquiry.blank? || vendor_business.blank? || vendor_membership.blank?

    errors.add(:vendor_enquiry, "must match the accepted quotation") unless vendor_quote.vendor_enquiry_id == vendor_enquiry_id
    errors.add(:vendor_business, "must match the quotation vendor") unless vendor_quote.vendor_enquiry.vendor_business_id == vendor_business_id
    errors.add(:vendor_membership, "must match the quotation vendor") unless vendor_quote.vendor_membership_id == vendor_membership_id
    errors.add(:vendor_quote, "must be accepted") unless vendor_quote.status == "accepted"
  end
end
