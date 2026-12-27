class CreateCustomerSavedVendors < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_saved_vendors, id: :uuid do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_business, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.timestamps
    end

    add_index :customer_saved_vendors, [:user_id, :vendor_business_id], unique: true,
              name: "index_customer_saved_vendors_on_user_and_vendor"
    add_index :customer_saved_vendors, [:user_id, :created_at, :id],
              name: "index_customer_saved_vendors_on_user_and_created_at"
  end
end
