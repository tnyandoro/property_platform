class VendorBusiness < ApplicationRecord
  has_many :vendor_memberships, dependent: :restrict_with_error
  has_many :vendor_team_invitations, dependent: :restrict_with_error
  has_many :vendor_team_activity_events, dependent: :restrict_with_error
  has_many :vendor_enquiries, dependent: :restrict_with_error
  has_many :vendor_quotes, through: :vendor_enquiries
  has_many :vendor_work_orders, dependent: :restrict_with_error
  has_many :vendor_reviews, dependent: :restrict_with_error
  has_many :vendor_portfolio_items, dependent: :destroy
  has_many :vendor_appointments, dependent: :restrict_with_error
  has_many :vendor_availability_rules, dependent: :destroy
  has_many :vendor_availability_exceptions, dependent: :destroy
  has_many :vendor_account_closure_requests, dependent: :restrict_with_error
  has_many :vendor_verification_applications, dependent: :restrict_with_error
  has_many :members, through: :vendor_memberships, source: :user
  has_many :organization_vendor_relationships, dependent: :restrict_with_error
  has_many :organizations, through: :organization_vendor_relationships
  has_many :vendor_service_areas, dependent: :restrict_with_error
  has_many :service_area_countries, through: :vendor_service_areas, source: :country
  has_many :vendor_service_categories, dependent: :restrict_with_error
  has_many :service_categories, through: :vendor_service_categories

  belongs_to :country
  belongs_to :registration_country, class_name: "Country", optional: true

  BUSINESS_TYPES = %w[company sole_trader partnership informal].freeze
  STATUSES = %w[pending verified rejected suspended closed].freeze

  validates :business_name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/ }
  validates :business_type, inclusion: { in: BUSINESS_TYPES }
  validates :status, inclusion: { in: STATUSES }
  validates :contact_email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :contact_phone, presence: true
  validates :registration_number, uniqueness: { scope: :registration_country_id }, allow_nil: true
  validate :time_zone_must_be_valid

  validate :registration_details_must_be_consistent
  validate :verification_metadata_must_be_consistent
  validate :closure_metadata_must_be_consistent

  scope :active, -> { where(status: "verified") }
  scope :pending_verification, -> { where(status: "pending") }
  scope :rejected, -> { where(status: "rejected") }
  scope :suspended, -> { where(status: "suspended") }
  scope :closed, -> { where(status: "closed") }

  private

  def time_zone_must_be_valid
    TZInfo::Timezone.get(time_zone)
  rescue TZInfo::InvalidTimezoneIdentifier
    errors.add(:time_zone, "is not a valid time zone")
  end

  def registration_details_must_be_consistent
    return if registration_number.blank? && registration_country_id.blank?
    return if registration_number.present? && registration_country_id.present?

    errors.add(:registration_number, "and registration country must either both be present or both be absent")
  end

  def verification_metadata_must_be_consistent
    if %w[verified closed].include?(status) && verified_at.blank?
      errors.add(:verified_at, "must be present for verified or closed businesses")
    elsif !%w[verified closed].include?(status) && verified_at.present?
      errors.add(:verified_at, "must be absent unless the business is verified or closed")
    end
  end

  def closure_metadata_must_be_consistent
    if status == "closed" && closed_at.blank?
      errors.add(:closed_at, "must be present for closed businesses")
    elsif status != "closed" && closed_at.present?
      errors.add(:closed_at, "must be absent unless the business is closed")
    end
  end
end
