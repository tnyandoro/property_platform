class AllowNewRelationshipAfterTermination < ActiveRecord::Migration[8.1]
  def change
    remove_index :organization_vendor_relationships,
                 name: "idx_org_vendor_relationships_unique_pair"

    add_index :organization_vendor_relationships,
              [ :organization_id, :vendor_business_id ],
              unique: true,
              where: "status <> 'terminated'",
              name: "idx_org_vendor_relationships_unique_active_pair"
  end
end
