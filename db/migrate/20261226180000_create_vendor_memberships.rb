class CreateVendorMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_memberships, id: :uuid do |t|
      t.references :vendor_business,
                   type: :uuid,
                   null: false,
                   foreign_key: { on_delete: :restrict }

      t.references :user,
                   type: :uuid,
                   null: false,
                   foreign_key: { on_delete: :restrict }

      t.references :added_by,
                   type: :uuid,
                   foreign_key: { to_table: :users, on_delete: :restrict }

      t.string :role, null: false
      t.string :status, null: false, default: "active"

      t.timestamps

      t.index [ :vendor_business_id, :user_id ],
              unique: true,
              name: "idx_vendor_memberships_business_user"

      t.index [ :user_id, :status ],
              name: "idx_vendor_memberships_user_status"

      t.index [ :vendor_business_id, :status, :role ],
              name: "idx_vendor_memberships_business_status_role"

      t.check_constraint(
        "role IN ('owner', 'manager', 'staff')",
        name: "vendor_memberships_role_check"
      )

      t.check_constraint(
        "status IN ('active', 'suspended', 'revoked')",
        name: "vendor_memberships_status_check"
      )
    end
  end
end
