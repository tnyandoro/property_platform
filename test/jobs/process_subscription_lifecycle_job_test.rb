require "test_helper"

class ProcessSubscriptionLifecycleJobTest < ActiveJob::TestCase
  test "expires trials and past-due subscriptions after their deadlines" do
    trial_org = Organization.create!(name: "Scheduled trial expiry")
    trial = OrganizationSubscription.start_trial!(organization: trial_org, plan_code: "starter")
    trial.update!(trial_started_at: 2.minutes.ago, trial_ends_at: 1.minute.ago)

    grace_org = Organization.create!(name: "Scheduled grace expiry")
    grace = grace_org.create_organization_subscription!(
      plan_code: "starter",
      status: "past_due",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 500,
      grace_period_ends_at: 1.minute.ago
    )

    ProcessSubscriptionLifecycleJob.perform_now

    assert_equal "expired", trial.reload.status
    assert_equal "expired", grace.reload.status
  end

  test "moves an expired paid period into its grace period" do
    organization = Organization.create!(name: "Scheduled billing expiry")
    subscription = organization.create_organization_subscription!(
      plan_code: "growth",
      status: "active",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 1_500,
      current_period_ends_at: 1.day.from_now
    )

    subscription.update!(current_period_ends_at: 1.minute.ago)
    ProcessSubscriptionLifecycleJob.perform_now

    assert_equal "past_due", subscription.reload.status
    assert subscription.grace_period_ends_at > Time.current
    assert subscription.access_granted?
  end
end
