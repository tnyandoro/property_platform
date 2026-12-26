class VendorServiceArea < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :country

  validates :region, :city, :suburb, :postal_code,
            length: { maximum: 120 },
            allow_blank: true

  validates :coverage_radius_km,
            numericality: { greater_than: 0 },
            allow_nil: true

  validate :location_must_be_specific_when_radius_is_present

  scope :in_country, ->(country) { where(country: country) }
  scope :in_region, ->(region) { where("LOWER(region) = ?", region.to_s.downcase) }
  scope :in_city, ->(city) { where("LOWER(city) = ?", city.to_s.downcase) }

  private

  def location_must_be_specific_when_radius_is_present
    return if coverage_radius_km.blank?
    return if city.present? || suburb.present? || postal_code.present?

    errors.add(:coverage_radius_km, "requires a city, suburb, or postal code")
  end
end
