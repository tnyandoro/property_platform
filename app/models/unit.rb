class Unit < ApplicationRecord
  include TenantScoped

  belongs_to :building
  belongs_to :property
  has_many :rooms

  validates :bedrooms, :bathrooms, numericality: { greater_than_or_equal_to: 0 }
  validates :unit_number, uniqueness: { scope: :property_id }, allow_blank: true
  validate :building_matches_property_and_organization

  private

  def building_matches_property_and_organization
    return unless building && property
    return if building.property_id == property_id && building.organization_id == organization_id

    errors.add(:building, "must belong to the same property and organization")
  end
end