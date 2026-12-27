class CreateInspectionCore < ActiveRecord::Migration[8.1]
  def change
    create_table :inspections, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, foreign_key: true
      t.references :property, null: false, type: :uuid, foreign_key: true
      t.references :inspector, null: false, type: :uuid, foreign_key: { to_table: :users }
      t.string :inspection_type, null: false
      t.date :inspected_on
      t.date :scheduled_on
      t.string :status, null: false, default: "draft"
      t.text :notes
      t.datetime :locked_at
      t.timestamps
    end

    add_index :inspections, [:organization_id, :inspection_type]
    add_index :inspections, [:organization_id, :property_id]
    add_index :inspections, [:organization_id, :status]
    add_check_constraint :inspections,
      "inspection_type IN ('move_in', 'move_out', 'routine', 'periodic')",
      name: "inspections_inspection_type_check"
    add_check_constraint :inspections,
      "status IN ('draft', 'in_progress', 'completed', 'locked')",
      name: "inspections_status_check"

    create_table :inspection_rooms, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, foreign_key: true
      t.references :inspection, null: false, type: :uuid, foreign_key: true
      t.references :property, null: false, type: :uuid
      t.references :building, null: false, type: :uuid
      t.references :unit, null: false, type: :uuid
      t.references :room, null: false, type: :uuid, foreign_key: true
      t.string :room_name, null: false
      t.string :room_type, null: false
      t.integer :floor_number
      t.text :notes
      t.timestamps
    end
    add_index :inspection_rooms, [:inspection_id, :room_id], unique: true
    add_index :inspection_rooms, [:organization_id, :inspection_id]
    add_index :inspection_rooms, [:organization_id, :property_id]

    create_table :inspection_items, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, foreign_key: true
      t.references :inspection, null: false, type: :uuid, foreign_key: true
      t.references :inspection_room, null: false, type: :uuid, foreign_key: true
      t.references :property_item, type: :uuid, foreign_key: { on_delete: :nullify }
      t.string :item_name, null: false
      t.string :item_type_name, null: false
      t.string :item_category
      t.string :condition, null: false
      t.integer :condition_score, null: false
      t.text :damage_description
      t.decimal :estimated_cost, precision: 12, scale: 2
      t.string :responsibility
      t.text :notes
      t.timestamps
    end
    add_index :inspection_items, [:inspection_id, :property_item_id]
    add_index :inspection_items, [:organization_id, :inspection_id]
    add_check_constraint :inspection_items,
      "condition IN ('good', 'fair', 'poor', 'damaged', 'missing')",
      name: "inspection_items_condition_check"
    add_check_constraint :inspection_items,
      "condition_score >= 1 AND condition_score <= 5",
      name: "inspection_items_condition_score_range"
    add_check_constraint :inspection_items,
      "responsibility IN ('landlord', 'tenant', 'shared', 'unknown')",
      name: "inspection_items_responsibility_check"
  end
end
