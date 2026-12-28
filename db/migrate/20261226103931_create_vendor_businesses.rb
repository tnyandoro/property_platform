class CreateVendorBusinesses < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_businesses, id: :uuid do |t|
      t.string :business_name, null: false
      t.string :legal_name
      t.string :slug, null: false, limit: 150
      t.text :description

      t.string :business_type, null: false

      t.string :registration_number
      t.references :country,
                   type: :uuid,
                   null: false,
                   foreign_key: { on_delete: :restrict }

      t.references :registration_country,
                   type: :uuid,
                   foreign_key: {
                     to_table: :countries,
                     on_delete: :restrict
                   }

      t.string :contact_email, null: false
      t.string :contact_phone, null: false
      t.string :website_url

      t.string :status, null: false, default: "pending"
      t.datetime :verified_at

      t.timestamps

      t.index :slug, unique: true

      t.index [ :registration_country_id, :registration_number ],
              unique: true,
              where: "registration_number IS NOT NULL",
              name: "idx_vendor_businesses_registration_identity"

      t.check_constraint(
        "business_type IN ('company', 'sole_trader', 'partnership', 'informal')",
        name: "vendor_businesses_business_type_check"
      )

      t.check_constraint(
        "status IN ('pending', 'verified', 'rejected', 'suspended')",
        name: "vendor_businesses_status_check"
      )

      t.check_constraint(
        "(registration_number IS NULL AND registration_country_id IS NULL) OR " \
        "(registration_number IS NOT NULL AND registration_country_id IS NOT NULL)",
        name: "vendor_businesses_registration_details_check"
      )

      t.check_constraint(
        "(status = 'verified' AND verified_at IS NOT NULL) OR " \
        "(status <> 'verified' AND verified_at IS NULL)",
        name: "vendor_businesses_verification_metadata_check"
      )

      t.check_constraint(
        "slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'",
        name: "vendor_businesses_slug_format"
      )
    end
  end
end
