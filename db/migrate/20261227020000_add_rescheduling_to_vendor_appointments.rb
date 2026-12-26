class AddReschedulingToVendorAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_appointments, :reschedule_requested_starts_at, :datetime
    add_column :vendor_appointments, :reschedule_requested_duration_minutes, :integer
    add_column :vendor_appointments, :reschedule_requested_at, :datetime

    add_check_constraint :vendor_appointments,
      "(reschedule_requested_starts_at IS NULL AND reschedule_requested_duration_minutes IS NULL AND reschedule_requested_at IS NULL) OR (reschedule_requested_starts_at IS NOT NULL AND reschedule_requested_duration_minutes BETWEEN 15 AND 480 AND reschedule_requested_at IS NOT NULL)",
      name: "vendor_appointments_reschedule_metadata_check"
  end
end
