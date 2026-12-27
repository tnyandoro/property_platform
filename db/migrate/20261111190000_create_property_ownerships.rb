class CreatePropertyOwnerships < ActiveRecord::Migration[8.1]
  def change
    create_table :property_ownerships, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, foreign_key: true
      t.references :property, null: false, type: :uuid, foreign_key: true
      t.references :party, null: false, type: :uuid, foreign_key: true
      t.decimal :ownership_percentage, precision: 5, scale: 2, null: false
      t.date :start_date, null: false
      t.date :end_date
      t.string :transfer_type
      t.decimal :transfer_value, precision: 15, scale: 2
      t.text :notes
      t.timestamps
    end

    add_index :property_ownerships, [:organization_id, :party_id]
    add_index :property_ownerships, [:organization_id, :property_id]
    add_index :property_ownerships, [:property_id, :start_date],
              name: "index_property_ownerships_on_property_and_start_date"
    add_check_constraint :property_ownerships,
      "ownership_percentage > 0 AND ownership_percentage <= 100",
      name: "property_ownerships_ownership_percentage_range"
  end
end
