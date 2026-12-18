class CountryCurrency < ApplicationRecord
  belongs_to :country
  belongs_to :currency

  validates :currency_id, uniqueness: { scope: :country_id }
  validate :default_currency_matches_country

  scope :active, -> { where(active: true) }

  private

  def default_currency_matches_country
    return unless is_default? && country && currency_id

    if country.default_currency_id != currency_id
      errors.add(:currency, "must match the country's configured default currency")
    end
  end
end
