class AddEmailDeliveryTrackingToTenantNotifications < ActiveRecord::Migration[8.1]
  def change
    add_column :tenant_notifications, :email_delivery_status, :string, null: false, default: "not_requested"
    add_column :tenant_notifications, :email_delivered_at, :datetime
    add_column :tenant_notifications, :email_delivery_error, :text

    add_check_constraint :tenant_notifications,
      "email_delivery_status IN ('not_requested', 'pending', 'delivered', 'failed', 'skipped')",
      name: "tenant_notifications_email_delivery_status_check"
  end
end
