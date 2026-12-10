class Unit < ApplicationRecord
  include TenantScoped

  BILLABLE_STATUSES = %w[active under_maintenance].freeze

  belongs_to :building
  belongs_to :property
  has_many :rooms

  validates :bedrooms, :bathrooms, numericality: { greater_than_or_equal_to: 0 }
  validates :unit_number, uniqueness: { scope: :property_id }, allow_blank: true
  validate :building_matches_property_and_organization
  before_save :enforce_subscription_unit_limit, if: :requires_unit_entitlement_check?

  private

  def requires_unit_entitlement_check?
    new_record? || (will_save_change_to_status? && BILLABLE_STATUSES.include?(status))
  end

  # The organization row is the serialization point. Holding this lock through
  # the surrounding save transaction prevents concurrent requests from both
  # consuming the final available unit slot.
  def enforce_subscription_unit_limit
    organization.with_lock do
      subscription = organization.organization_subscription
      # Existing organisations without a subscription are left untouched until
      # they explicitly choose a plan; once subscribed, entitlement is strict.
      return unless subscription

      unless subscription.access_granted?
        errors.add(:base, "The organisation subscription does not allow new units.")
        throw(:abort)
      end

      return if status == "inactive" || subscription.unit_limit.nil?

      current_count = organization.units.where(status: BILLABLE_STATUSES).where.not(id: id).count
      return if current_count < subscription.unit_limit

      errors.add(:base, "The organisation has reached its #{subscription.plan_code} plan unit limit.")
      throw(:abort)
    end
  end

  def building_matches_property_and_organization
    return unless building && property
    return if building.property_id == property_id && building.organization_id == organization_id

    errors.add(:building, "must belong to the same property and organization")
  end
end