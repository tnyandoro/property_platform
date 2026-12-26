class Country < ApplicationRecord
  belongs_to :default_currency, class_name: "Currency"

  has_many :country_currencies, dependent: :restrict_with_error
  has_many :currencies, through: :country_currencies

  has_many :vendor_businesses,
           dependent: :restrict_with_error

  has_many :registered_vendor_businesses,
           class_name: "VendorBusiness",
           foreign_key: :registration_country_id,
           dependent: :restrict_with_error

  validates :iso_code, presence: true, uniqueness: true, format: { with: /\A[A-Z]{2}\z/ }
  validates :name, :phone_calling_code, presence: true
  validates :phone_calling_code, format: { with: /\A\+[1-9]\d{0,3}\z/ }

  scope :active, -> { where(active: true) }

  def supports_currency?(currency_or_code)
    code = currency_or_code.respond_to?(:code) ? currency_or_code.code : currency_or_code.to_s
    country_currencies.active.joins(:currency).exists?(currencies: { code: code })
  end
end
