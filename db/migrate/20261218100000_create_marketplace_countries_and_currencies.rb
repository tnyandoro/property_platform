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

    now = Time.current
    currencies = [
      { id: SecureRandom.uuid, code: "ZAR", name: "South African Rand", symbol: "R", decimal_places: 2, active: true, created_at: now, updated_at: now },
      { id: SecureRandom.uuid, code: "USD", name: "United States Dollar", symbol: "$", decimal_places: 2, active: true, created_at: now, updated_at: now }
    ]
    currencies.each { |currency| execute insert_statement("currencies", currency) }
    currency_ids = currencies.index_by { |currency| currency[:code] }.transform_values { |currency| currency[:id] }

    countries = [
      { id: SecureRandom.uuid, iso_code: "ZA", name: "South Africa", phone_calling_code: "+27", default_currency_id: currency_ids.fetch("ZAR"), active: true, created_at: now, updated_at: now },
      { id: SecureRandom.uuid, iso_code: "ZW", name: "Zimbabwe", phone_calling_code: "+263", default_currency_id: currency_ids.fetch("USD"), active: true, created_at: now, updated_at: now }
    ]
    countries.each { |country| execute insert_statement("countries", country) }

    country_ids = countries.index_by { |country| country[:iso_code] }.transform_values { |country| country[:id] }
    [
      { country_id: country_ids.fetch("ZA"), currency_id: currency_ids.fetch("ZAR"), is_default: true },
      { country_id: country_ids.fetch("ZW"), currency_id: currency_ids.fetch("USD"), is_default: true }
    ].each do |record|
      record.merge!(id: SecureRandom.uuid, active: true, created_at: now, updated_at: now)
      execute insert_statement("country_currencies", record)
    end
  end

  def down
    drop_table :country_currencies
    drop_table :countries
    drop_table :currencies
  end

  private

  def insert_statement(table, attributes)
    columns = attributes.keys.map { |column| connection.quote_column_name(column) }.join(", ")
    values = attributes.values.map { |value| connection.quote(value) }.join(", ")
    "INSERT INTO #{connection.quote_table_name(table)} (#{columns}) VALUES (#{values})"
  end
end
