class OrganizationVendorRelationship < ApplicationRecord
  include VendorBusinessActivityGuard
  belongs_to :organization
  belongs_to :vendor_business
  belongs_to :created_by, class_name: "User"

  STATUSES = %w[pending active suspended terminated].freeze

  validates :status, inclusion: { in: STATUSES }
  validates :vendor_business_id,
            uniqueness: {
              scope: :organization_id,
              conditions: -> { where.not(status: "terminated") }
            },
            unless: :terminated?

  validate :lifecycle_metadata_must_match_status

  scope :pending, -> { where(status: "pending") }
  scope :active, -> { where(status: "active") }
  scope :suspended, -> { where(status: "suspended") }
  scope :terminated, -> { where(status: "terminated") }

  def active?
    status == "active"
  end

  def pending?
    status == "pending"
  end

  def suspended?
    status == "suspended"
  end

  def terminated?
    status == "terminated"
  end

  private

  def lifecycle_metadata_must_match_status
    if status == "pending" && activated_at.present?
      errors.add(:activated_at, "must be absent while the relationship is pending")
    elsif %w[active suspended].include?(status) && activated_at.blank?
      errors.add(:activated_at, "must be present for active or suspended relationships")
    end

    if status == "terminated" && terminated_at.blank?
      errors.add(:terminated_at, "must be present for terminated relationships")
    elsif status != "terminated" && terminated_at.present?
      errors.add(:terminated_at, "must be absent unless the relationship is terminated")
    end
  end
end
