class CreateMarketplaceCountriesAndCurrencies < ActiveRecord::Migration[8.1]
  def up
    create_table :currencies, id: :uuid do |t|
      t.string :code, null: false, limit: 3
      t.string :name, null: false
      t.string :symbol, null: false
      t.integer :decimal_places, null: false, default: 2
      t.boolean :active, null: false, default: true
      t.timestamps
      t.index :code, unique: true
      t.check_constraint "code ~ '^[A-Z]{3}$'", name: "currencies_iso_code_format"
      t.check_constraint "decimal_places BETWEEN 0 AND 4", name: "currencies_decimal_places_range"
    end

    create_table :countries, id: :uuid do |t|
      t.string :iso_code, null: false, limit: 2
      t.string :name, null: false
      t.string :phone_calling_code, null: false, limit: 5
      t.references :default_currency, type: :uuid, null: false, foreign_key: { to_table: :currencies }
      t.boolean :active, null: false, default: true
      t.timestamps
      t.index :iso_code, unique: true
      t.check_constraint "iso_code ~ '^[A-Z]{2}$'", name: "countries_iso_code_format"
    end

    create_table :country_currencies, id: :uuid do |t|
      t.references :country, type: :uuid, null: false, foreign_key: true
      t.references :currency, type: :uuid, null: false, foreign_key: true
      t.boolean :is_default, null: false, default: false
      t.boolean :active, null: false, default: true
      t.timestamps
      t.index [ :country_id, :currency_id ], unique: true
      t.index [ :country_id, :is_default ], unique: true, where: "is_default = TRUE",
              name: "index_country_currencies_one_default_per_country"
    end

  end

  def down
    drop_table :country_currencies
    drop_table :countries
    drop_table :currencies
  end

end
