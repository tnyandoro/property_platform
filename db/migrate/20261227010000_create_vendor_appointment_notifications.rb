class CreateVendorAppointmentNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_appointment_notifications, id: :uuid do |t|
      t.references :vendor_appointment, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.string :event_type, null: false
      t.string :recipient_type, null: false
      t.string :recipient_email, null: false
      t.string :recipient_name, null: false
      t.string :email_delivery_status, null: false, default: "pending"
      t.datetime :email_delivered_at
      t.text :email_delivery_error
      t.timestamps
    end

    add_index :vendor_appointment_notifications,
              [:vendor_appointment_id, :event_type, :recipient_email],
              unique: true, name: "idx_vendor_appointment_notifications_recipient"
    add_check_constraint :vendor_appointment_notifications,
      "event_type IN ('requested', 'confirmed', 'declined', 'cancelled')",
      name: "vendor_appointment_notifications_event_check"
    add_check_constraint :vendor_appointment_notifications,
      "recipient_type IN ('vendor', 'customer')",
      name: "vendor_appointment_notifications_recipient_type_check"
    add_check_constraint :vendor_appointment_notifications,
      "email_delivery_status IN ('pending', 'delivered', 'failed', 'skipped')",
      name: "vendor_appointment_notifications_delivery_status_check"
  end
end
