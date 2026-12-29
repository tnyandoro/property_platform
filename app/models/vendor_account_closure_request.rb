class VendorAccountClosureRequest < ApplicationRecord
  STATUSES = %w[pending approved rejected withdrawn].freeze
  MIN_REASON_LENGTH = 10
  MAX_REASON_LENGTH = 2_000
  MAX_REVIEW_NOTES_LENGTH = 2_000

  belongs_to :vendor_business
  belongs_to :requested_by, class_name: "User"
  belongs_to :reviewed_by, class_name: "User", optional: true
  belongs_to :withdrawn_by, class_name: "User", optional: true

  before_validation :normalize_text

  validates :status, inclusion: { in: STATUSES }
  validates :reason, presence: true,
    length: { minimum: MIN_REASON_LENGTH, maximum: MAX_REASON_LENGTH }
  validates :review_notes, length: { maximum: MAX_REVIEW_NOTES_LENGTH }, allow_blank: true
  validate :requester_must_be_an_active_owner, on: :create
  validate :lifecycle_metadata_must_match_status

  scope :pending, -> { where(status: "pending") }
  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def blockers(at: Time.current)
    VendorAccountClosureEligibility.new(vendor_business, at: at).blockers
  end

  def withdraw!(actor:, at: Time.current)
    with_lock do
      raise ActiveRecord::RecordInvalid, self unless status == "pending"
      raise ActiveRecord::RecordNotFound unless requested_by_id == actor.id

      update!(
        status: "withdrawn",
        withdrawn_by: actor,
        withdrawn_at: at
      )
    end
  end

  private

  def normalize_text
    self.reason = reason.to_s.strip
    self.review_notes = review_notes.to_s.strip.presence
  end

  def requester_must_be_an_active_owner
    return if vendor_business.blank? || requested_by.blank?
    return if vendor_business.vendor_memberships.active.owners.exists?(user_id: requested_by_id)

    errors.add(:requested_by, "must be an active owner of this vendor business")
  end

  def lifecycle_metadata_must_match_status
    case status
    when "pending"
      errors.add(:reviewed_by, "must be absent while pending") if reviewed_by_id.present? || reviewed_at.present?
      errors.add(:withdrawn_by, "must be absent while pending") if withdrawn_by_id.present? || withdrawn_at.present?
    when "approved", "rejected"
      errors.add(:reviewed_by, "and review date must both be present") if reviewed_by_id.blank? || reviewed_at.blank?
      errors.add(:withdrawn_by, "must be absent after review") if withdrawn_by_id.present? || withdrawn_at.present?
      if status == "rejected" && review_notes.to_s.strip.length < MIN_REASON_LENGTH
        errors.add(:review_notes, "must explain the rejection (at least #{MIN_REASON_LENGTH} characters)")
      end
    when "withdrawn"
      errors.add(:withdrawn_by, "and withdrawal date must both be present") if withdrawn_by_id.blank? || withdrawn_at.blank?
      errors.add(:reviewed_by, "must be absent after withdrawal") if reviewed_by_id.present? || reviewed_at.present?
    end
  end
end
