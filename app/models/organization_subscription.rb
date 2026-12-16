class OrganizationSubscription < ApplicationRecord
  belongs_to :organization
  has_many :linkwa_payments, dependent: :restrict_with_error
  has_many :linkwa_checkouts, dependent: :restrict_with_error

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
  validate :trial_dates_are_consistent

  scope :current, -> { where(status: %w[trialing active past_due]) }
  scope :trial_expired, ->(at = Time.current) { where(status: "trialing").where("trial_ends_at <= ?", at) }
  scope :grace_expired, ->(at = Time.current) { where(status: "past_due").where("grace_period_ends_at <= ?", at) }
  scope :billing_period_expired, ->(at = Time.current) {
    where(status: "active").where.not(current_period_ends_at: nil).where("current_period_ends_at <= ?", at)
  }

  def self.start_trial!(organization:, plan_code:)
    normalized_plan_code = plan_code.to_s
    plan = PLAN_CATALOG.fetch(normalized_plan_code) do
      raise ArgumentError, "Unknown subscription plan"
    end

    raise ArgumentError, "Enterprise plans require a sales agreement" if normalized_plan_code == "enterprise"

    now = Time.current
    create!(
      organization: organization,
      plan_code: normalized_plan_code,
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

  def trial_expired?(at: Time.current)
    trialing? && trial_ends_at.present? && trial_ends_at <= at
  end

  def access_granted?(at: Time.current)
    return trial_ends_at.present? && trial_ends_at > at if trialing?
    return current_period_ends_at.present? && current_period_ends_at > at if status == "active"
    return grace_period_ends_at.present? && grace_period_ends_at > at if status == "past_due"

    false
  end

  def active_unit_count
    organization.units.where(status: %w[active under_maintenance]).count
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

  # Anchor grace to the actual billing-period end, not the time the job runs.
  # If the job runs after the grace window, expire immediately.
  def begin_past_due!
    return false unless status == "active" && current_period_ends_at.present? && current_period_ends_at <= Time.current

    grace_ends_at = current_period_ends_at + GRACE_PERIOD
    update!(
      status: grace_ends_at > Time.current ? "past_due" : "expired",
      grace_period_ends_at: grace_ends_at
    )
  end

  def expire_trial!
    return false unless trial_expired?

    update!(status: "expired")
  end

  def expire_grace_period!
    return false unless status == "past_due" && grace_period_ends_at.present? && grace_period_ends_at <= Time.current

    update!(status: "expired")
  end

  private

  def trial_dates_are_consistent
    return unless trial_started_at.present? || trial_ends_at.present?
    return if trial_started_at.present? && trial_ends_at.present? && trial_ends_at > trial_started_at

    errors.add(:trial_ends_at, "must be after the trial start")
  end
end