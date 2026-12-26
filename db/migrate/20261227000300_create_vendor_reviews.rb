class CreateVendorReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_reviews, id: :uuid do |t|
      t.references :vendor_work_order, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :vendor_business, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :restrict }
      t.integer :rating, null: false
      t.text :comment
      t.timestamps
    end

    add_index :vendor_reviews, :vendor_work_order_id, unique: true
    add_index :vendor_reviews, [ :vendor_business_id, :created_at ]
    add_check_constraint :vendor_reviews, "rating BETWEEN 1 AND 5", name: "vendor_reviews_rating_check"
    add_check_constraint :vendor_reviews, "char_length(comment) <= 2000", name: "vendor_reviews_comment_length_check"
  end
end
