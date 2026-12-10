require "test_helper"

class OrganizationSubscriptionTest < ActiveSupport::TestCase
  test "starts a 45-day trial with the selected launch plan" do
    organization = Organization.create!(name: "Trial organisation")

    subscription = OrganizationSubscription.start_trial!(organization: organization, plan_code: "growth")

    assert_equal "growth", subscription.plan_code
    assert_equal "trialing", subscription.status
    assert_equal 1_500, subscription.price_cents
    assert_equal "USD", subscription.currency
    assert_in_delta 45.days.to_i, subscription.trial_ends_at - subscription.trial_started_at, 1
    assert subscription.access_granted?
  end

  test "uses the configured plan unit limits" do
    organization = Organization.create!(name: "Plan limits organisation")
    subscription = OrganizationSubscription.start_trial!(organization: organization, plan_code: "starter")

    assert_equal 5, subscription.unit_limit
    assert_equal 5, subscription.units_remaining
    assert subscription.within_unit_limit?
  end

  test "enterprise has no hard-coded unit limit" do
    organization = Organization.create!(name: "Enterprise organisation")
    subscription = organization.build_organization_subscription(
      plan_code: "enterprise",
      status: "active",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 0
    )

    assert_nil subscription.unit_limit
    assert subscription.within_unit_limit?
  end

  test "does not grant access after the trial end" do
    organization = Organization.create!(name: "Expired trial organisation")
    subscription = OrganizationSubscription.start_trial!(organization: organization, plan_code: "starter")
    subscription.update!(trial_ends_at: 1.minute.ago)

    assert subscription.trial_expired?
    assert_not subscription.access_granted?
    assert subscription.expire_trial!
    assert_equal "expired", subscription.reload.status
  end

  test "grants a past-due subscription access only during its grace period" do
    organization = Organization.create!(name: "Grace period organisation")
    subscription = organization.create_organization_subscription!(
      plan_code: "starter",
      status: "past_due",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 500,
      grace_period_ends_at: 1.day.from_now
    )

    assert subscription.access_granted?
    subscription.update!(grace_period_ends_at: 1.minute.ago)
    assert_not subscription.access_granted?
  end

  test "rejects unknown plans and does not start an enterprise trial" do
    organization = Organization.create!(name: "Invalid plan organisation")

    assert_raises(ArgumentError) do
      OrganizationSubscription.start_trial!(organization: organization, plan_code: "unlimited")
    end
    assert_raises(ArgumentError) do
      OrganizationSubscription.start_trial!(organization: organization, plan_code: "enterprise")
    end
    assert_not organization.reload.organization_subscription
  end

  test "does not grant active access without a finite billing period" do
    organization = Organization.create!(name: "Unbounded subscription organisation")
    subscription = organization.create_organization_subscription!(
      plan_code: "starter",
      status: "active",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 500
    )

    assert_not subscription.access_granted?
  end

  test "starts grace from the actual billing period end and expires overdue periods" do
    organization = Organization.create!(name: "Late billing job organisation")
    subscription = organization.create_organization_subscription!(
      plan_code: "starter",
      status: "active",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 500,
      current_period_ends_at: 2.days.ago
    )

    assert subscription.begin_past_due!
    assert_equal "past_due", subscription.reload.status
    assert_operator subscription.grace_period_ends_at, :<, Time.current
    assert_not subscription.access_granted?
  end

  test "lifecycle transitions are idempotent" do
    organization = Organization.create!(name: "Idempotent lifecycle organisation")
    subscription = OrganizationSubscription.start_trial!(organization: organization, plan_code: "starter")
    subscription.update!(trial_ends_at: 1.minute.ago)

    assert subscription.expire_trial!
    assert_not subscription.expire_trial!
    assert_equal "expired", subscription.reload.status
  end
end
