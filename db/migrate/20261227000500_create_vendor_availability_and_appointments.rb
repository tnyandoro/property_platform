class CreateVendorAvailabilityAndAppointments < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_businesses, :time_zone, :string, null: false, default: "Africa/Johannesburg"

    create_table :vendor_availability_rules, id: :uuid do |t|
      t.references :vendor_business, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.integer :weekday, null: false
      t.time :starts_at, null: false
      t.time :ends_at, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
      t.index [ :vendor_business_id, :weekday, :active ], name: "idx_vendor_availability_rules_lookup"
      t.check_constraint "weekday BETWEEN 0 AND 6", name: "vendor_availability_rules_weekday_check"
      t.check_constraint "starts_at < ends_at", name: "vendor_availability_rules_time_order_check"
    end

    create_table :vendor_availability_exceptions, id: :uuid do |t|
      t.references :vendor_business, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.date :exception_on, null: false
      t.boolean :available, null: false, default: false
      t.time :starts_at
      t.time :ends_at
      t.string :note, limit: 240
      t.timestamps
      t.index [ :vendor_business_id, :exception_on ], unique: true, name: "idx_vendor_availability_exceptions_unique_date"
      t.check_constraint "(available = false AND starts_at IS NULL AND ends_at IS NULL) OR (available = true AND starts_at IS NOT NULL AND ends_at IS NOT NULL AND starts_at < ends_at)", name: "vendor_availability_exceptions_window_check"
    end

    create_table :vendor_appointments, id: :uuid do |t|
      t.references :vendor_business, type: :uuid, null: false, foreign_key: { on_delete: :restrict }
      t.references :user, type: :uuid, foreign_key: { on_delete: :nullify }
      t.string :customer_name, null: false, limit: 120
      t.string :customer_email, null: false, limit: 254
      t.string :customer_phone, null: false, limit: 40
      t.string :subject, null: false, limit: 180
      t.text :message
      t.datetime :starts_at, null: false
      t.integer :duration_minutes, null: false, default: 60
      t.string :status, null: false, default: "requested"
      t.text :vendor_response
      t.datetime :responded_at
      t.timestamps
      t.index [ :vendor_business_id, :starts_at, :status ], name: "idx_vendor_appointments_schedule"
      t.index [ :user_id, :created_at ]
      t.check_constraint "duration_minutes BETWEEN 15 AND 480", name: "vendor_appointments_duration_check"
      t.check_constraint "status IN ('requested', 'confirmed', 'declined', 'cancelled', 'completed')", name: "vendor_appointments_status_check"
      t.check_constraint "(status IN ('requested', 'confirmed') AND responded_at IS NULL) OR (status IN ('declined', 'cancelled', 'completed') OR responded_at IS NOT NULL)", name: "vendor_appointments_response_metadata_check"
    end
  end
end
