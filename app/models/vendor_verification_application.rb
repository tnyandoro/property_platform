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
  validate :status_transition_must_be_valid, on: :update
  validate :submitted_snapshot_must_be_immutable, on: :update
  validate :snapshot_must_be_within_size_limit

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
      errors.add(:submitted_by, "must be absent while in draft") if submitted_by_id.present?
    when "submitted"
      errors.add(:submitted_at, "must be present") if submitted_at.blank?
      errors.add(:decided_at, "must be absent while awaiting review") if decided_at.present?
      errors.add(:submitted_by, "must be present") if submitted_by_id.blank?
    when "approved", "rejected"
      errors.add(:submitted_at, "must be present") if submitted_at.blank?
      errors.add(:decided_at, "must be present") if decided_at.blank?
      errors.add(:submitted_by, "must be present") if submitted_by_id.blank?
      errors.add(:vendor_verification_review, "must be recorded before a decision") if vendor_verification_review.blank?
      if status == "approved" && vendor_verification_review&.decision != "approved"
        errors.add(:vendor_verification_review, "must match the approval decision")
      elsif status == "rejected" && vendor_verification_review&.decision != "rejected"
        errors.add(:vendor_verification_review, "must match the rejection decision")
      end
    end
  end

  def status_transition_must_be_valid
    return unless will_save_change_to_status?

    previous_status = status_in_database
    allowed = {
      "draft" => ["submitted"],
      "submitted" => %w[approved rejected]
    }

    unless allowed.fetch(previous_status, []).include?(status)
      errors.add(:status, "cannot transition from #{previous_status} to #{status}")
    end
  end

  def submitted_snapshot_must_be_immutable
    return if status_in_database == "draft"

    errors.add(:profile_snapshot, "cannot be changed after submission") if will_save_change_to_profile_snapshot?
    errors.add(:submitted_by, "cannot be changed after submission") if will_save_change_to_submitted_by_id?
    errors.add(:submitted_at, "cannot be changed after submission") if will_save_change_to_submitted_at?
  end

  def snapshot_must_be_within_size_limit
    return unless submitted? && profile_snapshot.present?
    return if profile_snapshot.to_json.bytesize <= MAX_PROFILE_SNAPSHOT_SIZE

    errors.add(:profile_snapshot, "is too large")
  end
end
