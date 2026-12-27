class AddCustomerFeedbackToVendorAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_appointments, :customer_rating, :integer
    add_column :vendor_appointments, :customer_feedback, :text
  end
end
