class ProcessSubscriptionLifecycleJob < ApplicationJob
  queue_as :default

  def perform
    now = Time.current

    OrganizationSubscription.trial_expired(now).find_each do |subscription|
      transition(subscription) { |locked| locked.expire_trial! }
    end

    OrganizationSubscription.billing_period_expired(now).find_each do |subscription|
      transition(subscription) { |locked| locked.begin_past_due! }
    end

    OrganizationSubscription.grace_expired(now).find_each do |subscription|
      transition(subscription) { |locked| locked.expire_grace_period! }
    end
  end

  private

  def transition(subscription)
    subscription.with_lock do
      yield(subscription) if subscription.persisted?
    end
  rescue ActiveRecord::RecordNotFound
    # A concurrent administrative action may have removed the subscription.
    nil
  end
end