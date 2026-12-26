class CreateVendorPortfolioItems < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_portfolio_items, id: :uuid do |t|
      t.references :vendor_business, type: :uuid, null: false,
                   foreign_key: { on_delete: :cascade }
      t.references :service_category, type: :uuid,
                   foreign_key: { on_delete: :nullify }
      t.string :title, null: false, limit: 160
      t.text :description
      t.date :completed_on
      t.integer :position, null: false, default: 0
      t.datetime :published_at
      t.references :published_by, type: :uuid,
                   foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps

      t.index [ :vendor_business_id, :position, :created_at ],
              name: "idx_vendor_portfolio_items_order"
      t.check_constraint "position >= 0", name: "vendor_portfolio_items_position_nonnegative"
      t.check_constraint(
        "(published_at IS NULL AND published_by_id IS NULL) OR " \
        "(published_at IS NOT NULL AND published_by_id IS NOT NULL)",
        name: "vendor_portfolio_items_publication_metadata"
      )
    end
  end
end
