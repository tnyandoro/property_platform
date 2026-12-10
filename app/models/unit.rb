class Unit < ApplicationRecord
  include TenantScoped

  BILLABLE_STATUSES = %w[active under_maintenance].freeze

  belongs_to :building
  belongs_to :property
  has_many :rooms

  validates :bedrooms, :bathrooms, numericality: { greater_than_or_equal_to: 0 }
  validates :unit_number, uniqueness: { scope: :property_id }, allow_blank: true
  validate :building_matches_property_and_organization
  validate :organization_cannot_change, if: :persisted?
  before_save :enforce_subscription_unit_limit, if: :requires_unit_entitlement_check?

  private

  def requires_unit_entitlement_check?
    (new_record? && BILLABLE_STATUSES.include?(status)) ||
      (will_save_change_to_status? && BILLABLE_STATUSES.include?(status))
  end

  # The organisation row serializes concurrent writes competing for the final
  # unit slot. The lock is held inside the unit save transaction.
  def enforce_subscription_unit_limit
    organization.with_lock do
      subscription = organization.organization_subscription

      # Preserve existing organisations until they explicitly start a plan.
      return unless subscription

      unless subscription.access_granted?
        errors.add(:base, "The organisation subscription does not allow new units.")
        throw(:abort)
      end

      return if subscription.unit_limit.nil?

      current_count = organization.units.where(status: BILLABLE_STATUSES).where.not(id: id).count
      return if current_count < subscription.unit_limit

      errors.add(:base, "The organisation has reached its #{subscription.plan_code} plan unit limit.")
      throw(:abort)
    end
  end

  def organization_cannot_change
    return unless will_save_change_to_organization_id?

    errors.add(:organization, "cannot be changed after the unit is created")
  end

  def building_matches_property_and_organization
    return unless building && property
    return if building.property_id == property_id && building.organization_id == organization_id

    errors.add(:building, "must belong to the same property and organization")
  end
end