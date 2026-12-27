class AddTimeZoneToVendorBusinesses < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_businesses, :time_zone, :string, null: false, default: "UTC"
  end
end
