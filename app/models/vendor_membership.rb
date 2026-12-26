class VendorMembership < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :user
  belongs_to :added_by, class_name: "User", optional: true

  ROLES = %w[owner manager staff].freeze
  STATUSES = %w[active suspended revoked].freeze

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
    return if vendor_business.blank?
    return unless losing_active_owner?

    remaining_active_owners = vendor_business.vendor_memberships
      .active
      .owners
      .where.not(id: id)

    return if remaining_active_owners.exists?

    errors.add(:base, "The vendor business must retain at least one active owner")
  end

  def losing_active_owner?
    if new_record?
      return vendor_business.vendor_memberships.active.owners.none? &&
        !(role == "owner" && status == "active")
    end

    was_active_owner = role_in_database == "owner" && status_in_database == "active"
    return false unless was_active_owner
    return false if role == "owner" && status == "active"

    true
  end

  def prevent_membership_deletion
    errors.add(:base, "Vendor memberships must be revoked rather than deleted")
    throw(:abort)
  end
end
