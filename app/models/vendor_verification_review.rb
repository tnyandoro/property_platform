class VendorVerificationReview < ApplicationRecord
  DECISIONS = %w[approved rejected].freeze
  MIN_REJECTION_NOTES_LENGTH = 10
  MAX_NOTES_LENGTH = 2_000

  belongs_to :vendor_verification_application
  belongs_to :reviewed_by, class_name: "User"

  before_validation :normalize_notes

  validates :decision, inclusion: { in: DECISIONS }
  validates :reviewed_at, presence: true
  validates :notes, length: { maximum: MAX_NOTES_LENGTH }, allow_blank: true
  validate :rejection_must_include_explanation

  before_update :prevent_changes
  before_destroy :prevent_deletion

  scope :recent, -> { order(reviewed_at: :desc, id: :desc) }

  private

  def normalize_notes
    self.notes = notes.to_s.strip.presence
  end

  def rejection_must_include_explanation
    return unless decision == "rejected"
    return if notes.to_s.length >= MIN_REJECTION_NOTES_LENGTH

    errors.add(:notes, "must explain the rejection (at least #{MIN_REJECTION_NOTES_LENGTH} characters)")
  end

  def prevent_changes
    errors.add(:base, "Verification reviews are immutable")
    throw(:abort)
  end

  def prevent_deletion
    errors.add(:base, "Verification reviews cannot be deleted")
    throw(:abort)
  end
end
