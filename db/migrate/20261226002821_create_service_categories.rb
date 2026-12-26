
class CreateServiceCategories < ActiveRecord::Migration[8.1]
  def change
    create_table :service_categories, id: :uuid do |t|
      t.string :name, null: false
      t.string :slug, null: false, limit: 100
      t.text :description
      t.references :parent,
                   type: :uuid,
                   foreign_key: {
                     to_table: :service_categories,
                     on_delete: :restrict
                   }
      t.boolean :active, null: false, default: true
      t.integer :position, null: false, default: 0

      t.timestamps

      t.index :slug, unique: true
      t.index [ :active, :position ]
      t.check_constraint "slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'",
                         name: "service_categories_slug_format"
      t.check_constraint "position >= 0",
                         name: "service_categories_position_non_negative"
    end
  end
end
