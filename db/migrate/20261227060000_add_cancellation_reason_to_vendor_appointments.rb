class AddCancellationReasonToVendorAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_appointments, :cancellation_reason, :text
  end
end
