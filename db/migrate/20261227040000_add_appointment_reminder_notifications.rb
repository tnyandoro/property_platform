class AddAppointmentReminderNotifications < ActiveRecord::Migration[8.1]
  def up
    add_column :vendor_appointment_notifications, :reminder_for, :datetime

    remove_check_constraint :vendor_appointment_notifications,
      name: "vendor_appointment_notifications_event_check"
    add_check_constraint :vendor_appointment_notifications,
      "event_type IN ('requested', 'confirmed', 'declined', 'cancelled', 'reschedule_requested', 'reschedule_accepted', 'reschedule_declined', 'reminder_24_hours', 'reminder_1_hour')",
      name: "vendor_appointment_notifications_event_check"

    add_index :vendor_appointment_notifications,
      [:vendor_appointment_id, :event_type, :recipient_email, :reminder_for],
      unique: true,
      where: "event_type IN ('reminder_24_hours', 'reminder_1_hour')",
      name: "idx_vendor_appointment_reminders_unique"
  end

  def down
    remove_index :vendor_appointment_notifications, name: "idx_vendor_appointment_reminders_unique"
    remove_check_constraint :vendor_appointment_notifications, name: "vendor_appointment_notifications_event_check"
    add_check_constraint :vendor_appointment_notifications,
      "event_type IN ('requested', 'confirmed', 'declined', 'cancelled', 'reschedule_requested', 'reschedule_accepted', 'reschedule_declined')",
      name: "vendor_appointment_notifications_event_check"
    remove_column :vendor_appointment_notifications, :reminder_for
  end
end
