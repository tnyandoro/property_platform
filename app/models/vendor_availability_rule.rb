class VendorAvailabilityRule < ApplicationRecord
  belongs_to :vendor_business

  validates :weekday, inclusion: { in: 0..6 }
  validates :starts_at, :ends_at, presence: true
  validate :ends_after_start
  validate :does_not_overlap_active_rule

  scope :active, -> { where(active: true) }
  scope :for_weekday, ->(weekday) { active.where(weekday: weekday) }

  private

  def ends_after_start
    return if starts_at.blank? || ends_at.blank? || starts_at < ends_at

    errors.add(:ends_at, "must be after the start time")
  end

  def does_not_overlap_active_rule
    return unless active? && starts_at.present? && ends_at.present?

    overlaps = vendor_business.vendor_availability_rules.active
      .where(weekday: weekday)
      .where.not(id: id)
      .where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
    errors.add(:base, "Availability windows cannot overlap") if overlaps.exists?
  end
end
