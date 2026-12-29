class VendorVerificationDocument < ApplicationRecord
  MAX_FILE_SIZE = 15.megabytes
  ALLOWED_CONTENT_TYPES = %w[
    application/pdf
    image/jpeg
    image/png
  ].freeze
  RESOURCE_TYPES = %w[image raw].freeze
  SCAN_STATUSES = %w[pending clean rejected].freeze

  belongs_to :vendor_verification_application
  belongs_to :uploaded_by, class_name: "User"

  validates :document_type, presence: true, length: { maximum: 60 },
    format: { with: /\\A[a-z][a-z0-9_]*\\z/ }
  validates :storage_provider, inclusion: { in: %w[cloudinary] }
  validates :asset_id, presence: true, uniqueness: true
  validates :asset_public_id, presence: true, uniqueness: true
  validates :resource_type, inclusion: { in: RESOURCE_TYPES }
  validates :original_filename, presence: true
  validates :content_type, inclusion: { in: ALLOWED_CONTENT_TYPES }
  validates :byte_size, numericality: {
    only_integer: true,
    greater_than: 0,
    less_than_or_equal_to: MAX_FILE_SIZE
  }
  validates :scan_status, inclusion: { in: SCAN_STATUSES }

  validate :application_must_be_editable, on: :create
  validate :document_must_remain_unchanged_after_submission, on: :update

  before_destroy :prevent_deletion_after_submission

  scope :clean, -> { where(scan_status: "clean") }
  scope :pending_scan, -> { where(scan_status: "pending") }

  private

  def application_must_be_editable
    return if vendor_verification_application&.status == "draft"

    errors.add(:vendor_verification_application, "must be a draft to accept documents")
  end

  def document_must_remain_unchanged_after_submission
    return if vendor_verification_application&.status == "draft"

    errors.add(:base, "Documents cannot be changed after submission")
  end

  def prevent_deletion_after_submission
    return if vendor_verification_application&.status == "draft"

    errors.add(:base, "Documents cannot be deleted after submission")
    throw(:abort)
  end
end
