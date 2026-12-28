class CreateVendorServiceAreas < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_service_areas, id: :uuid do |t|
      t.references :vendor_business, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :country, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.string :region
      t.string :city
      t.string :suburb
      t.string :postal_code
      t.decimal :coverage_radius_km, precision: 8, scale: 2
      t.timestamps
    end

    add_index :vendor_service_areas,
              "vendor_business_id, country_id, "               "lower(COALESCE(region, '')), lower(COALESCE(city, '')), "               "lower(COALESCE(suburb, '')), lower(COALESCE(postal_code, ''))",
              unique: true,
              name: "idx_vendor_service_areas_unique_location"

    add_index :vendor_service_areas, [ :country_id, :region, :city ],
              name: "idx_vendor_service_areas_geographic_lookup"

    add_check_constraint :vendor_service_areas,
                         "coverage_radius_km IS NULL OR coverage_radius_km > 0",
                         name: "vendor_service_areas_positive_radius_check"
  end
end
