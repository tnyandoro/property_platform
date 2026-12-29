class User < ApplicationRecord
  has_secure_password

  belongs_to :legacy_organization, class_name: "Organization", foreign_key: :organization_id, optional: true

  has_many :organization_memberships, dependent: :restrict_with_error
  has_many :vendor_memberships, dependent: :restrict_with_error
  has_many :customer_saved_vendors, dependent: :restrict_with_error
  has_many :saved_vendor_businesses, through: :customer_saved_vendors, source: :vendor_business
  has_many :vendor_businesses, through: :vendor_memberships
  has_many :access_token_revocations, dependent: :delete_all
  has_many :member_organizations, through: :organization_memberships, source: :organization
  has_many :property_assignments
  has_many :properties, through: :property_assignments
  has_many :party_accounts, dependent: :restrict_with_error
  has_many :tenant_profiles, through: :party_accounts
  has_many :platform_administrator_grants, dependent: :restrict_with_error
  has_many :submitted_vendor_verification_applications, class_name: "VendorVerificationApplication", foreign_key: :submitted_by_id, dependent: :restrict_with_error
  has_many :uploaded_vendor_verification_documents, class_name: "VendorVerificationDocument", foreign_key: :uploaded_by_id, dependent: :restrict_with_error
  has_many :vendor_verification_reviews, foreign_key: :reviewed_by_id, dependent: :restrict_with_error

  ORGANIZATION_ROLES = %w[member administrator].freeze
  OWNER_CAPABILITIES = %w[view_owner_portfolio propose_lease_renewals].freeze

  attr_accessor :skip_initial_organization_membership

  validates :email, presence: true, uniqueness: { scope: :organization_id }
  validates :first_name, :last_name, presence: true
  validates :organization_role, inclusion: { in: ORGANIZATION_ROLES }, if: -> { has_attribute?(:organization_role) }

  normalizes :email, with: ->(email) { email.strip.downcase }

  after_create :create_initial_organization_membership

  def membership_for(organization)
    organization_id = organization.respond_to?(:id) ? organization.id : organization
    organization_memberships.active.find_by(organization_id: organization_id)
  end

  def member_of?(organization)
    membership_for(organization).present?
  end

  def platform_administrator?
    platform_administrator_grants.active.exists?
  end

  def verified_owner_party_ids(organization)
    party_accounts.verified.where(organization_id: organization).pluck(:party_id)
  end

  def owner_of_property?(property)
    return false unless property

    PropertyOwnership.active_on(Date.current).where(
      organization_id: property.organization_id,
      property_id: property.id,
      party_id: verified_owner_party_ids(property.organization_id),
      verification_status: "verified"
    ).exists?
  end

  def authorized_for_property?(property, capability)
    return false unless property

    platform_admin = platform_administrator?
    membership = membership_for(property.organization_id)
    return true if platform_admin || membership&.administrator?
    return true if owner_of_property?(property) && OWNER_CAPABILITIES.include?(capability)
    return false unless membership

    property_assignments
      .where(property_id: property.id, organization_id: property.organization_id)
      .where("starts_at <= ?", Time.current)
      .where("ends_at IS NULL OR ends_at >= ?", Time.current)
      .any? { |assignment| assignment.has_capability?(capability) }
  end

  private

  def create_initial_organization_membership
    return if skip_initial_organization_membership || legacy_organization.blank?

    organization_memberships.create!(
      organization: legacy_organization,
      role: organization_role.presence || "member",
      status: "active"
    )
  end
end
