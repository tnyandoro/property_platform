class AddVendorFeedbackResponseToVendorAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_appointments, :vendor_feedback_response, :text
    add_column :vendor_appointments, :vendor_feedback_responded_at, :datetime
  end
end
