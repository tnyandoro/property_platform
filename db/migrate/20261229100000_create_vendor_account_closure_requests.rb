class CreateVendorAccountClosureRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_businesses, :closed_at, :datetime

    remove_check_constraint :vendor_businesses, name: "vendor_businesses_status_check"
    add_check_constraint :vendor_businesses,
      "status IN ('pending', 'verified', 'rejected', 'suspended', 'closed')",
      name: "vendor_businesses_status_check"

    remove_check_constraint :vendor_businesses, name: "vendor_businesses_verification_metadata_check"
    add_check_constraint :vendor_businesses,
      "(status = 'verified' AND verified_at IS NOT NULL) OR status = 'closed' OR (status NOT IN ('verified', 'closed') AND verified_at IS NULL)",
      name: "vendor_businesses_verification_metadata_check"

    add_check_constraint :vendor_businesses,
      "(status = 'closed' AND closed_at IS NOT NULL) OR (status <> 'closed' AND closed_at IS NULL)",
      name: "vendor_businesses_closure_metadata_check"

    create_table :vendor_account_closure_requests, id: :uuid do |t|
      t.uuid :vendor_business_id, null: false
      t.uuid :requested_by_id, null: false
      t.uuid :reviewed_by_id
      t.uuid :withdrawn_by_id
      t.string :status, null: false, default: "pending"
      t.text :reason, null: false
      t.text :review_notes
      t.datetime :reviewed_at
      t.datetime :withdrawn_at
      t.timestamps
    end

    add_index :vendor_account_closure_requests, :vendor_business_id,
      unique: true, where: "status = 'pending'",
      name: "idx_vendor_closure_requests_one_pending"
    add_index :vendor_account_closure_requests, [:status, :created_at],
      name: "idx_vendor_closure_requests_status_created"
    add_index :vendor_account_closure_requests, :requested_by_id
    add_index :vendor_account_closure_requests, :reviewed_by_id
    add_index :vendor_account_closure_requests, :withdrawn_by_id

    add_check_constraint :vendor_account_closure_requests,
      "status IN ('pending', 'approved', 'rejected', 'withdrawn')",
      name: "vendor_account_closure_requests_status_check"
    add_check_constraint :vendor_account_closure_requests,
      "length(btrim(reason)) >= 10",
      name: "vendor_account_closure_requests_reason_check"
    add_check_constraint :vendor_account_closure_requests,
      <<~SQL.squish,
        (status = 'pending' AND reviewed_by_id IS NULL AND reviewed_at IS NULL AND withdrawn_by_id IS NULL AND withdrawn_at IS NULL)
        OR (status IN ('approved', 'rejected') AND reviewed_by_id IS NOT NULL AND reviewed_at IS NOT NULL AND withdrawn_by_id IS NULL AND withdrawn_at IS NULL)
        OR (status = 'withdrawn' AND reviewed_by_id IS NULL AND reviewed_at IS NULL AND withdrawn_by_id IS NOT NULL AND withdrawn_at IS NOT NULL)
      SQL
      name: "vendor_account_closure_requests_lifecycle_check"
    add_check_constraint :vendor_account_closure_requests,
      "status <> 'rejected' OR (review_notes IS NOT NULL AND length(btrim(review_notes)) >= 10)",
      name: "vendor_account_closure_requests_rejection_notes_check"

    add_foreign_key :vendor_account_closure_requests, :vendor_businesses, on_delete: :restrict
    add_foreign_key :vendor_account_closure_requests, :users, column: :requested_by_id, on_delete: :restrict
    add_foreign_key :vendor_account_closure_requests, :users, column: :reviewed_by_id, on_delete: :restrict
    add_foreign_key :vendor_account_closure_requests, :users, column: :withdrawn_by_id, on_delete: :restrict
  end
end
