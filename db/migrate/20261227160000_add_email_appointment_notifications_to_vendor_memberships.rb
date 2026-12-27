class AddEmailAppointmentNotificationsToVendorMemberships < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_memberships, :email_appointment_notifications, :boolean, null: false, default: true
  end
end
