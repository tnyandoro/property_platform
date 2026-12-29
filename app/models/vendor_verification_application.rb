class VendorVerificationApplication < ApplicationRecord
  STATUSES = %w[draft submitted approved rejected].freeze
  MAX_PROFILE_SNAPSHOT_SIZE = 100_000

  belongs_to :vendor_business
  belongs_to :submitted_by, class_name: "User", optional: true

  has_many :vendor_verification_documents,
    dependent: :restrict_with_error

  has_one :vendor_verification_review,
    dependent: :restrict_with_error

  validates :status, inclusion: { in: STATUSES }
  validates :profile_snapshot, presence: true, if: :submitted?
  validate :lifecycle_metadata_must_match_status

  scope :draft, -> { where(status: "draft") }
  scope :submitted, -> { where(status: "submitted") }
  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def submitted?
    status == "submitted"
  end

  def decided?
    %w[approved rejected].include?(status)
  end

  private

  def lifecycle_metadata_must_match_status
    case status
    when "draft"
      errors.add(:submitted_at, "must be absent while in draft") if submitted_at.present?
      errors.add(:decided_at, "must be absent while in draft") if decided_at.present?
    when "submitted"
      errors.add(:submitted_at, "must be present") if submitted_at.blank?
      errors.add(:decided_at, "must be absent while awaiting review") if decided_at.present?
      errors.add(:submitted_by, "must be present") if submitted_by_id.blank?
    when "approved", "rejected"
      errors.add(:submitted_at, "must be present") if submitted_at.blank?
      errors.add(:decided_at, "must be present") if decided_at.blank?
      errors.add(:submitted_by, "must be present") if submitted_by_id.blank?
    end
  end
end
