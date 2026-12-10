class CreateOrganizationSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :organization_subscriptions, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, foreign_key: true, index: { unique: true }
      t.string :plan_code, null: false
      t.string :status, null: false, default: "trialing"
      t.string :billing_interval, null: false, default: "monthly"
      t.string :currency, null: false, default: "USD"
      t.integer :price_cents, null: false, default: 0
      t.datetime :trial_started_at
      t.datetime :trial_ends_at
      t.datetime :current_period_starts_at
      t.datetime :current_period_ends_at
      t.datetime :grace_period_ends_at
      t.datetime :cancelled_at
      t.string :payment_provider
      t.string :provider_customer_reference
      t.string :provider_subscription_reference

      t.timestamps
    end

    add_check_constraint :organization_subscriptions,
      "plan_code IN ('starter', 'growth', 'professional', 'enterprise')",
      name: "organization_subscriptions_plan_code_check"
    add_check_constraint :organization_subscriptions,
      "status IN ('trialing', 'active', 'past_due', 'expired', 'cancelled')",
      name: "organization_subscriptions_status_check"
    add_check_constraint :organization_subscriptions,
      "billing_interval IN ('monthly', 'annual')",
      name: "organization_subscriptions_billing_interval_check"
    add_check_constraint :organization_subscriptions,
      "price_cents >= 0",
      name: "organization_subscriptions_price_cents_check"
  end
end