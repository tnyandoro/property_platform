class Currency < ApplicationRecord
  has_many :country_currencies, dependent: :restrict_with_error
  has_many :countries, through: :country_currencies

  validates :code, presence: true, uniqueness: true, format: { with: /\\A[A-Z]{3}\\z/ }
  validates :name, :symbol, presence: true
  validates :decimal_places, numericality: { only_integer: true, in: 0..4 }
end
