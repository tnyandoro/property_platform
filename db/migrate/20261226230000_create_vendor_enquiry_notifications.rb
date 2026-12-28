class CreateVendorEnquiryNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_enquiry_notifications, id: :uuid do |t|
      t.references :vendor_enquiry, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_membership, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.string :email_delivery_status, null: false, default: "not_requested"
      t.datetime :email_delivered_at
      t.text :email_delivery_error
      t.timestamps
    end

    add_index :vendor_enquiry_notifications,
              [ :vendor_enquiry_id, :vendor_membership_id ],
              unique: true,
              name: "idx_vendor_enquiry_notifications_recipient"
    add_index :vendor_enquiry_notifications, [ :vendor_membership_id, :created_at ],
              name: "idx_vendor_enquiry_notifications_membership"
    add_check_constraint :vendor_enquiry_notifications,
                         "email_delivery_status IN ('not_requested', 'pending', 'delivered', 'failed', 'skipped')",
                         name: "vendor_enquiry_notifications_delivery_status_check"
  end
end
