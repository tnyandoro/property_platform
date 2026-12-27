class AddVendorInvitationExpiryActivity < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :vendor_team_activity_events, name: "vendor_team_activity_event_type_check"
    add_check_constraint :vendor_team_activity_events,
      "event_type IN ('member_added', 'member_reactivated', 'member_role_changed', 'member_access_revoked', 'invitation_sent', 'invitation_resent', 'invitation_revoked', 'invitation_accepted', 'invitation_expired')",
      name: "vendor_team_activity_event_type_check"
  end
end
