class CreateVendorQuotes < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_quotes, id: :uuid do |t|
      t.references :vendor_enquiry, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_membership, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :currency, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.integer :amount_minor_units, null: false
      t.text :description, null: false
      t.text :terms
      t.string :status, null: false, default: "draft"
      t.datetime :expires_at
      t.datetime :sent_at
      t.datetime :responded_at
      t.text :response_note
      t.timestamps
    end

    add_index :vendor_quotes, [ :vendor_enquiry_id, :created_at ]
    add_index :vendor_quotes, [ :vendor_membership_id, :status ]
    add_check_constraint :vendor_quotes, "amount_minor_units > 0", name: "vendor_quotes_amount_positive"
    add_check_constraint :vendor_quotes,
                         "status IN ('draft', 'sent', 'accepted', 'rejected', 'expired', 'withdrawn')",
                         name: "vendor_quotes_status_check"
    add_check_constraint :vendor_quotes,
                         "(status = 'draft' AND sent_at IS NULL) OR (status <> 'draft' AND sent_at IS NOT NULL)",
                         name: "vendor_quotes_sent_metadata_check"
    add_check_constraint :vendor_quotes,
                         "(status IN ('accepted', 'rejected') AND responded_at IS NOT NULL) OR (status NOT IN ('accepted', 'rejected') AND responded_at IS NULL)",
                         name: "vendor_quotes_response_metadata_check"
  end
end
