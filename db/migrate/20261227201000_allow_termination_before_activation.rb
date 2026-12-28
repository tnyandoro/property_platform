class AllowTerminationBeforeActivation < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :organization_vendor_relationships,
                            name: "organization_vendor_relationships_activation_metadata_check"

    add_check_constraint :organization_vendor_relationships,
                         "(status = 'pending' AND activated_at IS NULL) OR (status IN ('active', 'suspended') AND activated_at IS NOT NULL) OR status = 'terminated'",
                         name: "organization_vendor_relationships_activation_metadata_check"
  end
end
