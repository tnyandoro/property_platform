class AddCancellationInitiatorToVendorAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_appointments, :cancellation_initiator, :string
  end
end
