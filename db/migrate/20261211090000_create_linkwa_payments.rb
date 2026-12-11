class CreateLinkwaPayments < ActiveRecord::Migration[8.1]
  def change
    add_column :organization_subscriptions, :provider_payment_link_id, :string
    add_column :organization_subscriptions, :checkout_url, :string
    add_index :organization_subscriptions, :provider_payment_link_id, unique: true

    create_table :linkwa_payments, id: :uuid do |t|
      t.references :organization_subscription, null: false, type: :uuid, foreign_key: true
      t.string :payment_reference, null: false
      t.string :receipt_id
      t.string :external_payment_link_id, null: false
      t.integer :amount_cents, null: false
      t.string :currency, null: false
      t.string :status, null: false, default: "pending"
      t.datetime :paid_at
      t.jsonb :payload, null: false, default: {}

      t.timestamps
    end

    add_index :linkwa_payments, :payment_reference, unique: true
    add_index :linkwa_payments, :external_payment_link_id
    add_check_constraint :linkwa_payments, "amount_cents > 0", name: "linkwa_payments_amount_positive"
    add_check_constraint :linkwa_payments, "status IN ('pending', 'paid', 'review')", name: "linkwa_payments_status_check"
  end
end
