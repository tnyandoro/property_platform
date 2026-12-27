class CreateVendorTeamInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_team_invitations, id: :uuid do |t|
      t.references :vendor_business, type: :uuid, null: false, foreign_key: { on_delete: :restrict }
      t.references :invited_by, type: :uuid, null: false, foreign_key: { to_table: :users, on_delete: :restrict }
      t.references :accepted_user, type: :uuid, foreign_key: { to_table: :users, on_delete: :restrict }
      t.references :revoked_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :restrict }
      t.string :email, null: false
      t.string :role, null: false
      t.string :token_digest, null: false
      t.string :status, null: false, default: "pending"
      t.datetime :expires_at, null: false
      t.datetime :accepted_at
      t.datetime :revoked_at
      t.datetime :expired_at
      t.timestamps
      t.index [:vendor_business_id, :email], unique: true, where: "status = 'pending'", name: "idx_vendor_team_invitations_pending_email"
      t.index :token_digest, unique: true
      t.check_constraint "role IN ('manager', 'staff')", name: "vendor_team_invitations_role_check"
      t.check_constraint "status IN ('pending', 'accepted', 'revoked', 'expired')", name: "vendor_team_invitations_status_check"
    end
  end
end
