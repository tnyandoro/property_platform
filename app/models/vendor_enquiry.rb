class VendorEnquiry < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :service_category, optional: true
  belongs_to :organization, optional: true
  belongs_to :property, optional: true
  belongs_to :user, optional: true

  STATUSES = %w[new in_progress quoted won lost closed].freeze
  SOURCES = %w[marketplace property organization].freeze

  validates :contact_name, :contact_email, :contact_phone, :subject, :message, presence: true
  validates :contact_name, length: { maximum: 120 }
  validates :contact_email, length: { maximum: 254 }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :contact_phone, length: { maximum: 40 }
  validates :subject, length: { maximum: 180 }
  validates :message, length: { minimum: 10, maximum: 5000 }
  validates :status, inclusion: { in: STATUSES }
  validates :source, inclusion: { in: SOURCES }
  validate :vendor_must_be_verified
  validate :category_must_be_offered
  validate :property_must_belong_to_organization

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  private

  def vendor_must_be_verified
    return if vendor_business&.status == "verified"

    errors.add(:vendor_business, "must be verified to receive enquiries")
  end

  def category_must_be_offered
    return if service_category.blank? || vendor_business.blank?
    return if vendor_business.service_categories.active.exists?(id: service_category_id)

    errors.add(:service_category, "is not offered by this vendor")
  end

  def property_must_belong_to_organization
    return if property.blank? || organization.blank?
    return if property.organization_id == organization_id

    errors.add(:property, "must belong to the selected organization")
  end
end
