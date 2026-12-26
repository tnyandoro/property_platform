class CreateOrganizationVendorRelationships < ActiveRecord::Migration[8.1]
  def change
    create_table :organization_vendor_relationships, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_business, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :created_by, null: false, type: :uuid, foreign_key: { to_table: :users, on_delete: :restrict }
      t.string :status, null: false, default: "pending"
      t.text :notes
      t.datetime :activated_at
      t.datetime :terminated_at
      t.timestamps
    end

    add_index :organization_vendor_relationships,
              [ :organization_id, :vendor_business_id ],
              unique: true,
              name: "idx_org_vendor_relationships_unique_pair"

    add_index :organization_vendor_relationships,
              [ :organization_id, :status ],
              name: "idx_org_vendor_relationships_org_status"

    add_index :organization_vendor_relationships,
              [ :vendor_business_id, :status ],
              name: "idx_org_vendor_relationships_vendor_status"

    add_check_constraint :organization_vendor_relationships,
                         "status IN ('pending', 'active', 'suspended', 'terminated')",
                         name: "organization_vendor_relationships_status_check"

    add_check_constraint :organization_vendor_relationships,
                         "(status = 'terminated' AND terminated_at IS NOT NULL) OR (status <> 'terminated' AND terminated_at IS NULL)",
                         name: "organization_vendor_relationships_termination_metadata_check"

    add_check_constraint :organization_vendor_relationships,
                         "(status = 'pending' AND activated_at IS NULL) OR (status <> 'pending' AND activated_at IS NOT NULL)",
                         name: "organization_vendor_relationships_activation_metadata_check"
  end
end
