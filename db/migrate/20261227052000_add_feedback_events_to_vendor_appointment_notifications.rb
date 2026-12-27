class AddFeedbackEventsToVendorAppointmentNotifications < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :vendor_appointment_notifications,
      name: "vendor_appointment_notifications_event_check"
    add_check_constraint :vendor_appointment_notifications,
      "event_type IN ('requested', 'confirmed', 'declined', 'cancelled', 'reschedule_requested', 'reschedule_accepted', 'reschedule_declined', 'reminder_24_hours', 'reminder_1_hour', 'customer_feedback_received', 'vendor_feedback_responded')",
      name: "vendor_appointment_notifications_event_check"
  end

  def down
    if select_value("SELECT 1 FROM vendor_appointment_notifications WHERE event_type IN ('customer_feedback_received', 'vendor_feedback_responded') LIMIT 1")
      raise ActiveRecord::IrreversibleMigration, "Feedback notifications exist"
    end

    remove_check_constraint :vendor_appointment_notifications,
      name: "vendor_appointment_notifications_event_check"
    add_check_constraint :vendor_appointment_notifications,
      "event_type IN ('requested', 'confirmed', 'declined', 'cancelled', 'reschedule_requested', 'reschedule_accepted', 'reschedule_declined', 'reminder_24_hours', 'reminder_1_hour')",
      name: "vendor_appointment_notifications_event_check"
  end
end
