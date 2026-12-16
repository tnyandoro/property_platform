class CreateLinkwaCheckouts < ActiveRecord::Migration[8.1]
  def change
    create_table :linkwa_checkouts, id: :uuid do |t|
      t.references :organization_subscription,
        null: false,
        type: :uuid,
        foreign_key: true

      t.string :plan_code, null: false
      t.string :billing_interval, null: false
      t.integer :amount_cents, null: false
      t.string :currency, null: false

      t.string :status, null: false, default: "creating"
      t.string :external_payment_link_id
      t.text :checkout_url

      t.jsonb :provider_response, null: false, default: {}
      t.text :failure_reason

      t.datetime :provider_created_at
      t.datetime :paid_at
      t.datetime :completed_at
      t.datetime :expires_at

      t.timestamps
    end

    add_index :linkwa_checkouts,
      :external_payment_link_id,
      unique: true,
      where: "external_payment_link_id IS NOT NULL"

    add_index :linkwa_checkouts,
      :organization_subscription_id,
      unique: true,
      where: "status IN ('creating', 'pending')",
      name: "index_linkwa_checkouts_one_pending_per_subscription"

    add_check_constraint :linkwa_checkouts,
      "amount_cents > 0",
      name: "linkwa_checkouts_amount_positive"

    add_check_constraint :linkwa_checkouts,
      "plan_code IN ('starter', 'growth', 'professional')",
      name: "linkwa_checkouts_plan_code_check"

    add_check_constraint :linkwa_checkouts,
      "billing_interval IN ('monthly', 'annual')",
      name: "linkwa_checkouts_billing_interval_check"

    add_check_constraint :linkwa_checkouts,
      "currency IN ('USD', 'ZAR')",
      name: "linkwa_checkouts_currency_check"

    add_check_constraint :linkwa_checkouts,
      "status IN ('creating', 'pending', 'paid', 'review', 'failed', 'expired', 'cancelled')",
      name: "linkwa_checkouts_status_check"

    add_reference :linkwa_payments,
      :linkwa_checkout,
      type: :uuid,
      null: true,
      foreign_key: true
  end
end
