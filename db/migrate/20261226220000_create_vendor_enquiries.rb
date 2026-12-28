class CreateVendorEnquiries < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_enquiries, id: :uuid do |t|
      t.references :vendor_business, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :service_category, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :organization, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :property, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :user, type: :uuid, foreign_key: { on_delete: :restrict }
      t.string :contact_name, null: false
      t.string :contact_email, null: false
      t.string :contact_phone, null: false
      t.string :subject, null: false
      t.text :message, null: false
      t.string :status, null: false, default: "new"
      t.string :source, null: false, default: "marketplace"
      t.timestamps
    end

    add_index :vendor_enquiries, [ :vendor_business_id, :status, :created_at ],
              name: "idx_vendor_enquiries_vendor_status_created"
    add_index :vendor_enquiries, [ :user_id, :created_at ]
    add_check_constraint :vendor_enquiries,
                         "status IN ('new', 'in_progress', 'quoted', 'won', 'lost', 'closed')",
                         name: "vendor_enquiries_status_check"
    add_check_constraint :vendor_enquiries,
                         "source IN ('marketplace', 'property', 'organization')",
                         name: "vendor_enquiries_source_check"
    add_check_constraint :vendor_enquiries,
                         "(property_id IS NULL OR organization_id IS NOT NULL)",
                         name: "vendor_enquiries_property_organization_check"
  end
end
