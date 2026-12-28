class VendorAvailabilityException < ApplicationRecord
  belongs_to :vendor_business

  validates :exception_on, presence: true, uniqueness: { scope: :vendor_business_id }
  validates :note, length: { maximum: 240 }
  validate :availability_window_is_valid

  private

  def availability_window_is_valid
    if available?
      errors.add(:starts_at, "is required when adding special availability") if starts_at.blank?
      errors.add(:ends_at, "is required when adding special availability") if ends_at.blank?
      errors.add(:ends_at, "must be after the start time") if starts_at.present? && ends_at.present? && starts_at >= ends_at
    elsif starts_at.present? || ends_at.present?
      errors.add(:base, "Unavailable dates cannot include an availability window")
    end
  end
end
