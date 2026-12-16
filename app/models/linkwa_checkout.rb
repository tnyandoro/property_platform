class LinkwaCheckout < ApplicationRecord
  belongs_to :organization_subscription
  has_many :linkwa_payments, dependent: :restrict_with_error

  EXPIRY_WINDOW = 30.minutes

  STATUSES = %w[
    creating pending paid review failed expired cancelled
  ].freeze

  PLAN_CODES = %w[starter growth professional].freeze
  BILLING_INTERVALS = %w[monthly annual].freeze
  CURRENCIES = %w[USD ZAR].freeze

  validates :plan_code, inclusion: { in: PLAN_CODES }
  validates :billing_interval, inclusion: { in: BILLING_INTERVALS }
  validates :currency, inclusion: { in: CURRENCIES }
  validates :amount_cents,
    numericality: { only_integer: true, greater_than: 0 }
  validates :status, inclusion: { in: STATUSES }
  validates :external_payment_link_id, uniqueness: true, allow_nil: true

  scope :open, -> { where(status: %w[creating pending]) }
  scope :recent, -> { order(created_at: :desc) }

  def open?
    %w[creating pending].include?(status)
  end

  def expired?
    open? && (expires_at || created_at + EXPIRY_WINDOW) <= Time.current
  end

  def terminal?
    !open?
  end
end
