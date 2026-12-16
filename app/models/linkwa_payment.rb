class LinkwaPayment < ApplicationRecord
  belongs_to :organization_subscription
  belongs_to :linkwa_checkout, optional: true

  STATUSES = %w[pending paid review].freeze

  validates :payment_reference, presence: true, uniqueness: true
  validates :external_payment_link_id, :currency, presence: true
  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :status, inclusion: { in: STATUSES }
end
