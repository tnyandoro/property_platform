class VendorMembership < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :user
  belongs_to :added_by, class_name: "User", optional: true

  has_many :vendor_enquiry_notifications, dependent: :restrict_with_error

  ROLES = %w[owner manager staff].freeze
  STATUSES = %w[active suspended revoked].freeze

  attribute :email_enquiry_notifications, :boolean, default: true

  validates :role, inclusion: { in: ROLES }
  validates :status, inclusion: { in: STATUSES }
  validates :user_id, uniqueness: { scope: :vendor_business_id }

  validate :vendor_business_must_retain_an_active_owner

  before_destroy :prevent_membership_deletion

  scope :active, -> { where(status: "active") }
  scope :owners, -> { where(role: "owner") }
  scope :managers, -> { where(role: "manager") }
  scope :staff, -> { where(role: "staff") }

  def active?
    status == "active"
  end

  def owner?
    active? && role == "owner"
  end

  def manager?
    active? && role == "manager"
  end

  def staff?
    active? && role == "staff"
  end

  private

  def vendor_business_must_retain_an_active_owner
    return if vendor_business.blank? || owner?

    remaining_active_owners = vendor_business.vendor_memberships
      .active
      .owners
      .where.not(id: id)

    return if remaining_active_owners.exists?

    errors.add(:base, "The vendor business must retain at least one active owner")
  end

  def prevent_membership_deletion
    errors.add(:base, "Vendor memberships must be revoked rather than deleted")
    throw(:abort)
  end
end
