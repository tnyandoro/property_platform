class CreateVendorServiceCategories < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_service_categories, id: :uuid do |t|
      t.references :vendor_business,
                   type: :uuid,
                   null: false,
                   foreign_key: { on_delete: :restrict }
      t.references :service_category,
                   type: :uuid,
                   null: false,
                   foreign_key: { on_delete: :restrict }
      t.timestamps
    end

    add_index :vendor_service_categories,
              [ :vendor_business_id, :service_category_id ],
              unique: true,
              name: "idx_vendor_service_categories_unique_pair"

    add_index :vendor_service_categories,
              [ :service_category_id, :vendor_business_id ],
              name: "idx_vendor_service_categories_category_vendor"
  end
end
