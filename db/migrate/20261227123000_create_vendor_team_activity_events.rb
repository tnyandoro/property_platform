class CreateVendorTeamActivityEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_team_activity_events, id: :uuid do |t|
      t.references :vendor_business, type: :uuid, null: false, foreign_key: { on_delete: :restrict }
      t.references :actor, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :event_type, null: false
      t.string :subject_type, null: false
      t.uuid :subject_id, null: false
      t.jsonb :metadata, null: false, default: {}
      t.datetime :occurred_at, null: false
    end
    add_index :vendor_team_activity_events, [ :vendor_business_id, :occurred_at, :id ], name: "idx_vendor_team_activity_business_time"
    add_index :vendor_team_activity_events, [ :subject_type, :subject_id ], name: "idx_vendor_team_activity_subject"
    add_check_constraint :vendor_team_activity_events,
      "event_type IN ('member_added', 'member_reactivated', 'member_role_changed', 'member_access_revoked', 'invitation_sent', 'invitation_resent', 'invitation_revoked', 'invitation_accepted')",
      name: "vendor_team_activity_event_type_check"
  end
end
