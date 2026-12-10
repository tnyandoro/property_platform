class OrganizationSubscription < ApplicationRecord
  belongs_to :organization

  PLAN_CATALOG = {
    "starter" => { monthly_cents: 500, annual_cents: 5_000, unit_limit: 5 },
    "growth" => { monthly_cents: 1_500, annual_cents: 15_000, unit_limit: 30 },
    "professional" => { monthly_cents: 3_500, annual_cents: 35_000, unit_limit: 100 },
    "enterprise" => { monthly_cents: nil, annual_cents: nil, unit_limit: nil }
  }.freeze

  STATUSES = %w[trialing active past_due expired cancelled].freeze
  BILLING_INTERVALS = %w[monthly annual].freeze
  TRIAL_DURATION = 45.days
  GRACE_PERIOD = 7.days

  validates :plan_code, inclusion: { in: PLAN_CATALOG.keys }
  validates :status, inclusion: { in: STATUSES }
  validates :billing_interval, inclusion: { in: BILLING_INTERVALS }
  validates :currency, inclusion: { in: %w[USD ZAR] }
  validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :current, -> { where(status: %w[trialing active past_due]) }

  def self.start_trial!(organization:, plan_code:)
    plan = PLAN_CATALOG.fetch(plan_code.to_s) do
      raise ArgumentError, "Unknown subscription plan"
    end

    raise ArgumentError, "Enterprise plans require a sales agreement" if plan_code.to_s == "enterprise"

    now = Time.current
    create!(
      organization: organization,
      plan_code: plan_code,
      status: "trialing",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: plan.fetch(:monthly_cents),
      trial_started_at: now,
      trial_ends_at: now + TRIAL_DURATION
    )
  end

  def trialing?
    status == "trialing"
  end

  def trial_expired?
    trialing? && trial_ends_at.present? && trial_ends_at <= Time.current
  end

  def access_granted?
    return trial_ends_at.present? && trial_ends_at.future? if trialing?
    return current_period_ends_at.nil? || current_period_ends_at.future? if status == "active"
    return grace_period_ends_at.present? && grace_period_ends_at.future? if status == "past_due"

    false
  end

  def active_unit_count
    organization.units.count
  end

  def unit_limit
    PLAN_CATALOG.fetch(plan_code).fetch(:unit_limit)
  end

  def within_unit_limit?
    unit_limit.nil? || active_unit_count <= unit_limit
  end

  def units_remaining
    return nil if unit_limit.nil?

    [unit_limit - active_unit_count, 0].max
  end

  def start_grace_period!
    update!(status: "past_due", grace_period_ends_at: GRACE_PERIOD.from_now)
  end

  def expire_trial!
    return false unless trial_expired?

    update!(status: "expired")
  end
end