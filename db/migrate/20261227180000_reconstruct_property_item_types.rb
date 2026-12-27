class ReconstructPropertyItemTypes < ActiveRecord::Migration[8.1]
  def up
    create_table :item_types, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, foreign_key: true
      t.string :name, null: false
      t.string :category
      t.text :description
      t.timestamps
    end

    add_index :item_types, [:organization_id, :category]
    add_index :item_types, [:organization_id, :name], unique: true

    execute <<~SQL
      INSERT INTO item_types (id, organization_id, name, category, created_at, updated_at)
      SELECT gen_random_uuid(),
             organization_id,
             initcap(replace(item_type, '_', ' ')),
             item_type,
             CURRENT_TIMESTAMP,
             CURRENT_TIMESTAMP
      FROM property_items
      GROUP BY organization_id, item_type
    SQL

    add_reference :property_items, :item_type, type: :uuid, foreign_key: true
    add_reference :property_items, :building, type: :uuid, foreign_key: true
    add_reference :property_items, :unit, type: :uuid, foreign_key: true
    add_reference :property_items, :property, type: :uuid, foreign_key: true
    add_column :property_items, :installed_at, :date
    add_column :property_items, :serial_number, :string

    execute <<~SQL
      UPDATE property_items
      SET item_type_id = item_types.id
      FROM item_types
      WHERE item_types.organization_id = property_items.organization_id
        AND item_types.category = property_items.item_type
    SQL

    execute <<~SQL
      UPDATE property_items
      SET building_id = units.building_id,
          unit_id = units.id,
          property_id = units.property_id
      FROM rooms
      INNER JOIN units ON units.id = rooms.unit_id
      WHERE property_items.room_id = rooms.id
        AND (property_items.building_id IS NULL
          OR property_items.unit_id IS NULL
          OR property_items.property_id IS NULL)
    SQL

    change_column_null :property_items, :item_type_id, false
    change_column_null :property_items, :building_id, false
    change_column_null :property_items, :unit_id, false
    change_column_null :property_items, :property_id, false
    remove_column :property_items, :item_type, :string

    add_index :property_items, [:organization_id, :building_id]
    add_index :property_items, [:organization_id, :unit_id]
    add_index :property_items, [:organization_id, :property_id]
  end

  def down
    add_column :property_items, :item_type, :string

    execute <<~SQL
      UPDATE property_items
      SET item_type = item_types.category
      FROM item_types
      WHERE item_types.id = property_items.item_type_id
    SQL

    remove_index :property_items, [:organization_id, :property_id]
    remove_index :property_items, [:organization_id, :unit_id]
    remove_index :property_items, [:organization_id, :building_id]
    remove_reference :property_items, :property, foreign_key: true
    remove_reference :property_items, :unit, foreign_key: true
    remove_reference :property_items, :building, foreign_key: true
    remove_reference :property_items, :item_type, foreign_key: true
    remove_column :property_items, :serial_number
    remove_column :property_items, :installed_at
    drop_table :item_types
  end
end
