class AddCoordinatesToVendorServiceAreas < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_service_areas, :latitude, :decimal, precision: 10, scale: 7
    add_column :vendor_service_areas, :longitude, :decimal, precision: 10, scale: 7

    add_check_constraint :vendor_service_areas,
                         "(latitude IS NULL AND longitude IS NULL) OR (latitude IS NOT NULL AND longitude IS NOT NULL)",
                         name: "vendor_service_areas_coordinate_pair_check"

    add_check_constraint :vendor_service_areas,
                         "latitude IS NULL OR latitude BETWEEN -90 AND 90",
                         name: "vendor_service_areas_latitude_range_check"

    add_check_constraint :vendor_service_areas,
                         "longitude IS NULL OR longitude BETWEEN -180 AND 180",
                         name: "vendor_service_areas_longitude_range_check"
  end
end
