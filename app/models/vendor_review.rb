class VendorReview < ApplicationRecord
  belongs_to :vendor_work_order
  belongs_to :vendor_business
  belongs_to :user

  validates :rating, numericality: { only_integer: true, in: 1..5 }
  validates :comment, length: { maximum: 2_000 }, allow_nil: true
  validates :vendor_work_order_id, uniqueness: true
  validate :associations_must_match_work_order
  validate :customer_must_have_confirmed_completion

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  private

  def associations_must_match_work_order
    return if vendor_work_order.blank? || vendor_business.blank?

    errors.add(:vendor_business, "must match the work order vendor") unless vendor_work_order.vendor_business_id == vendor_business_id
  end

  def customer_must_have_confirmed_completion
    return if vendor_work_order.blank? || user.blank?
    return if vendor_work_order.customer_responses.exists?(user_id: user_id, response_type: "confirmed")

    errors.add(:vendor_work_order, "must be confirmed by this customer before reviewing")
  end
end
