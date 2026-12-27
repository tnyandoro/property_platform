class AddTimeZoneToVendorBusinesses < ActiveRecord::Migration[8.1]
  def change
    change_column_default :vendor_businesses, :time_zone,
                          from: "Africa/Johannesburg", to: "UTC"
  end
end
