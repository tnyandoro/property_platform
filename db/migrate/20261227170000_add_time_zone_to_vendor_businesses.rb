class AddTimeZoneToVendorBusinesses < ActiveRecord::Migration[8.1]
  # The vendor business creation migration already defines time_zone with
  # Africa/Johannesburg as its default. Keep this historical migration as a
  # no-op so fresh databases do not attempt to alter it again.
  def change
  end
end
