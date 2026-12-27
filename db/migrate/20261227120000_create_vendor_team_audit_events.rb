class CreateVendorTeamAuditEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_team_audit_events, id: :uuid do |t|
      t.references :vendor_business, type: :uuid, null: false, foreign_key: { on_delete: :restrict }
      t.references :actor, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :event_type, null: false
      t.string :subject_email
      t.string :subject_role
      t.jsonb :details, null: false, default: {}
      t.datetime :occurred_at, null: false
      t.timestamps
      t.index [ :vendor_business_id, :occurred_at, :id ], name: "idx_vendor_team_audit_events_timeline"
      t.check_constraint "event_type IN ('member_added', 'member_restored', 'member_role_changed', 'member_access_revoked', 'invitation_sent', 'invitation_resent', 'invitation_revoked', 'invitation_accepted')", name: "vendor_team_audit_events_type_check"
    end
  end
end
