class VendorPortfolioItem < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :service_category, optional: true
  belongs_to :published_by, class_name: "User", optional: true
  has_one_attached :photo

  MAX_PHOTO_SIZE = 10 * 1024 * 1024
  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze

  validates :title, presence: true, length: { maximum: 160 }
  validates :description, length: { maximum: 3_000 }, allow_nil: true
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :photo_must_be_attached
  validate :photo_must_be_supported
  validate :publication_metadata_must_be_consistent

  scope :published, -> { where.not(published_at: nil).order(:position, :created_at, :id) }
  scope :ordered, -> { order(:position, :created_at, :id) }

  def published?
    published_at.present? && published_by_id.present?
  end

  private

  def photo_must_be_attached
    errors.add(:photo, "must be attached") unless photo.attached?
  end

  def photo_must_be_supported
    return unless photo.attached?

    blob = photo.blob
    errors.add(:photo, "must be a JPEG, PNG, or WebP image") unless PHOTO_TYPES.include?(blob.content_type)
    errors.add(:photo, "must be 10 MiB or smaller") if blob.byte_size > MAX_PHOTO_SIZE
  end

  def publication_metadata_must_be_consistent
    if published_at.present? != published_by_id.present?
      errors.add(:published_at, "and publisher must be present together")
    end
  end
end
