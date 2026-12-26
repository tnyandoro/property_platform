class ExpandVendorAppointmentNotificationEvents < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :vendor_appointment_notifications,
      name: "vendor_appointment_notifications_event_check"

    add_check_constraint :vendor_appointment_notifications,
      "event_type IN ('requested', 'confirmed', 'declined', 'cancelled', 'reschedule_requested', 'reschedule_accepted', 'reschedule_declined')",
      name: "vendor_appointment_notifications_event_check"

    remove_index :vendor_appointment_notifications,
      name: "idx_vendor_appointment_notifications_recipient"

    add_index :vendor_appointment_notifications,
      [:vendor_appointment_id, :event_type, :recipient_email],
      unique: true,
      where: "event_type IN ('requested', 'confirmed', 'declined', 'cancelled')",
      name: "idx_vendor_appointment_notifications_unique_status"

    add_index :vendor_appointment_notifications,
      [:vendor_appointment_id, :event_type, :recipient_email],
      name: "idx_vendor_appointment_notifications_reschedules"
  end

  def down
    remove_index :vendor_appointment_notifications,
      name: "idx_vendor_appointment_notifications_reschedules"
    remove_index :vendor_appointment_notifications,
      name: "idx_vendor_appointment_notifications_unique_status"

    add_index :vendor_appointment_notifications,
      [:vendor_appointment_id, :event_type, :recipient_email],
      unique: true,
      name: "idx_vendor_appointment_notifications_recipient"

    remove_check_constraint :vendor_appointment_notifications,
      name: "vendor_appointment_notifications_event_check"

    add_check_constraint :vendor_appointment_notifications,
      "event_type IN ('requested', 'confirmed', 'declined', 'cancelled')",
      name: "vendor_appointment_notifications_event_check"
  end
end
