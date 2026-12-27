class CompletePropertyRegistryStructure < ActiveRecord::Migration[8.1]
  def up
    add_reference :units, :property, type: :uuid, foreign_key: true
    add_column :units, :floor_area, :decimal, precision: 12, scale: 2
    add_column :units, :floor_number, :integer
    add_column :units, :parking_spaces, :integer, null: false, default: 0
    add_column :units, :unit_subtype, :string
    add_column :units, :status, :string, null: false, default: "active"

    execute <<~SQL
      UPDATE units
      SET property_id = buildings.property_id
      FROM buildings
      WHERE units.building_id = buildings.id
        AND units.property_id IS NULL
    SQL
    change_column_null :units, :property_id, false

    add_index :units, [:organization_id, :property_id]
    add_index :units, [:property_id, :status]
    add_index :units, [:property_id, :unit_number], unique: true
    add_index :units, :status
    add_check_constraint :units, "parking_spaces >= 0",
                         name: "units_parking_spaces_non_negative"
    add_check_constraint :units,
                         "status IN ('active', 'inactive', 'under_maintenance')",
                         name: "units_status_check"
    add_check_constraint :units,
                         "unit_type IN ('residential', 'commercial', 'office', 'retail', 'industrial', 'mixed_use', 'other')",
                         name: "units_unit_type_check"

    rename_column :rooms, :name, :room_name
    add_reference :rooms, :property, type: :uuid, foreign_key: true
    add_reference :rooms, :building, type: :uuid, foreign_key: true
    add_column :rooms, :floor_area, :decimal, precision: 10, scale: 2
    add_column :rooms, :status, :string, null: false, default: "active"
    add_column :rooms, :condition, :string

    execute <<~SQL
      UPDATE rooms
      SET property_id = units.property_id,
          building_id = units.building_id
      FROM units
      WHERE rooms.unit_id = units.id
        AND (rooms.property_id IS NULL OR rooms.building_id IS NULL)
    SQL
    change_column_null :rooms, :property_id, false
    change_column_null :rooms, :building_id, false

    add_index :rooms, [:organization_id, :property_id]
    add_index :rooms, :status
    add_index :rooms, [:unit_id, :room_name], unique: true
    add_index :rooms, [:unit_id, :status]
    add_check_constraint :rooms,
                         "status IN ('active', 'inactive', 'under_maintenance')",
                         name: "rooms_status_check"
  end

  def down
    remove_check_constraint :rooms, name: "rooms_status_check"
    remove_index :rooms, [:unit_id, :status]
    remove_index :rooms, [:unit_id, :room_name]
    remove_index :rooms, :status
    remove_index :rooms, [:organization_id, :property_id]
    remove_column :rooms, :condition
    remove_column :rooms, :status
    remove_column :rooms, :floor_area
    remove_reference :rooms, :building, foreign_key: true
    remove_reference :rooms, :property, foreign_key: true
    rename_column :rooms, :room_name, :name

    remove_check_constraint :units, name: "units_unit_type_check"
    remove_check_constraint :units, name: "units_status_check"
    remove_check_constraint :units, name: "units_parking_spaces_non_negative"
    remove_index :units, :status
    remove_index :units, [:property_id, :unit_number]
    remove_index :units, [:property_id, :status]
    remove_index :units, [:organization_id, :property_id]
    remove_column :units, :status
    remove_column :units, :unit_subtype
    remove_column :units, :parking_spaces
    remove_column :units, :floor_number
    remove_column :units, :floor_area
    remove_reference :units, :property, foreign_key: true
  end
end
