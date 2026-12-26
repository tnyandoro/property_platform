class CreateVendorWorkOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_work_orders, id: :uuid do |t|
      t.references :vendor_quote, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_enquiry, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_business, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_membership, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.string :status, null: false, default: "scheduled"
      t.datetime :scheduled_for
      t.datetime :started_at
      t.datetime :completed_at
      t.datetime :cancelled_at
      t.text :completion_note
      t.timestamps
    end

    add_index :vendor_work_orders, :vendor_quote_id, unique: true
    add_index :vendor_work_orders, [ :vendor_business_id, :status, :created_at ]
    add_check_constraint :vendor_work_orders,
                         "status IN ('scheduled', 'in_progress', 'completed', 'cancelled')",
                         name: "vendor_work_orders_status_check"
    add_check_constraint :vendor_work_orders,
                         "(status = 'in_progress' AND started_at IS NOT NULL) OR (status <> 'in_progress' AND started_at IS NULL)",
                         name: "vendor_work_orders_started_metadata_check"
    add_check_constraint :vendor_work_orders,
                         "(status = 'completed' AND completed_at IS NOT NULL) OR (status <> 'completed' AND completed_at IS NULL)",
                         name: "vendor_work_orders_completed_metadata_check"
    add_check_constraint :vendor_work_orders,
                         "(status = 'cancelled' AND cancelled_at IS NOT NULL) OR (status <> 'cancelled' AND cancelled_at IS NULL)",
                         name: "vendor_work_orders_cancelled_metadata_check"
  end
end
