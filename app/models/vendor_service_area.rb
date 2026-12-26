class VendorServiceArea < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :country

  validates :region, :city, :suburb, :postal_code,
            length: { maximum: 120 },
            allow_blank: true

  validates :coverage_radius_km,
            numericality: { greater_than: 0 },
            allow_nil: true

  validates :latitude,
            numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 },
            allow_nil: true

  validates :longitude,
            numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 },
            allow_nil: true

  before_validation :normalize_location_fields
  after_commit :enqueue_geocoding, on: %i[create update]

  validate :location_must_be_specific_when_radius_is_present
  validate :coordinates_must_be_provided_together

  scope :in_country, ->(country) { where(country: country) }
  scope :in_region, ->(region) { where("LOWER(region) = ?", region.to_s.downcase) }
  scope :in_city, ->(city) { where("LOWER(city) = ?", city.to_s.downcase) }

  private

  def enqueue_geocoding
    location_fields = %w[country_id region city suburb postal_code]
    return if (previous_changes.keys & location_fields).empty?
    return if (saved_change_to_latitude? || saved_change_to_longitude?) && latitude.present? && longitude.present?
    return if [ region, city, suburb, postal_code ].all?(&:blank?)

    VendorServiceAreaGeocodingJob.perform_later(self)
  end

  def normalize_location_fields
    %i[region city suburb].each do |attribute|
      value = self[attribute].to_s.squish
      self[attribute] = value.presence
    end

    postal = postal_code.to_s.squish.upcase
    self.postal_code = postal.presence
  end

  def location_must_be_specific_when_radius_is_present
    return if coverage_radius_km.blank?
    return if city.present? || suburb.present? || postal_code.present?

    errors.add(:coverage_radius_km, "requires a city, suburb, or postal code")
  end

  def coordinates_must_be_provided_together
    return if latitude.nil? == longitude.nil?

    errors.add(:latitude, "and longitude must be provided together")
  end
end
