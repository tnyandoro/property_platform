class CreateVendorWorkOrderCustomerResponses < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_work_order_customer_responses, id: :uuid do |t|
      t.references :vendor_work_order, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.string :response_type, null: false
      t.text :note
      t.timestamps
    end

    add_index :vendor_work_order_customer_responses,
              [ :vendor_work_order_id, :created_at ],
              name: "index_work_order_customer_responses_on_order_and_created"
    add_check_constraint :vendor_work_order_customer_responses,
                         "response_type IN ('confirmed', 'issue_reported')",
                         name: "vendor_work_order_customer_responses_type_check"
  end
end
