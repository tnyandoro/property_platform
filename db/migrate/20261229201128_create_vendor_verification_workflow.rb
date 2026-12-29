class CreateVendorVerificationWorkflow < ActiveRecord::Migration[8.1]
  def change
    create_table :vendor_verification_applications, id: :uuid do |t|
      t.uuid :vendor_business_id, null: false
      t.uuid :submitted_by_id
      t.string :status, null: false, default: "draft"
      t.jsonb :profile_snapshot, null: false, default: {}
      t.datetime :submitted_at
      t.datetime :decided_at
      t.timestamps
    end

    add_index :vendor_verification_applications, :vendor_business_id,
      unique: true,
      where: "status IN ('draft', 'submitted')",
      name: "idx_vendor_verification_one_active_application"

    add_index :vendor_verification_applications, [:status, :created_at],
      name: "idx_vendor_verification_applications_status_created"

    add_index :vendor_verification_applications, :submitted_by_id

    add_check_constraint :vendor_verification_applications,
      "status IN ('draft', 'submitted', 'approved', 'rejected')",
      name: "vendor_verification_applications_status_check"

    add_check_constraint :vendor_verification_applications,
      "(status = 'draft' AND submitted_at IS NULL AND decided_at IS NULL) OR " \
      "(status = 'submitted' AND submitted_at IS NOT NULL AND decided_at IS NULL) OR " \
      "(status IN ('approved', 'rejected') AND submitted_at IS NOT NULL AND decided_at IS NOT NULL)",
      name: "vendor_verification_applications_lifecycle_check"

    create_table :vendor_verification_documents, id: :uuid do |t|
      t.uuid :vendor_verification_application_id, null: false
      t.uuid :uploaded_by_id, null: false
      t.string :document_type, null: false
      t.string :storage_provider, null: false, default: "cloudinary"
      t.string :asset_public_id, null: false
      t.string :resource_type, null: false
      t.string :original_filename, null: false
      t.string :content_type, null: false
      t.bigint :byte_size, null: false
      t.string :checksum
      t.string :scan_status, null: false, default: "pending"
      t.timestamps
    end

    add_index :vendor_verification_documents,
      :vendor_verification_application_id,
      name: "idx_vendor_verification_documents_application"

    add_index :vendor_verification_documents, :asset_public_id,
      unique: true

    add_index :vendor_verification_documents, :uploaded_by_id

    add_check_constraint :vendor_verification_documents,
      "resource_type IN ('image', 'raw')",
      name: "vendor_verification_documents_resource_type_check"

    add_check_constraint :vendor_verification_documents,
      "content_type IN ('application/pdf', 'image/jpeg', 'image/png')",
      name: "vendor_verification_documents_content_type_check"

    add_check_constraint :vendor_verification_documents,
      "byte_size > 0 AND byte_size <= 15728640",
      name: "vendor_verification_documents_byte_size_check"

    add_check_constraint :vendor_verification_documents,
      "scan_status IN ('pending', 'clean', 'rejected')",
      name: "vendor_verification_documents_scan_status_check"

    add_check_constraint :vendor_verification_documents,
      "storage_provider = 'cloudinary'",
      name: "vendor_verification_documents_storage_provider_check"

    create_table :vendor_verification_reviews, id: :uuid do |t|
      t.uuid :vendor_verification_application_id, null: false
      t.uuid :reviewed_by_id, null: false
      t.string :decision, null: false
      t.text :notes
      t.datetime :reviewed_at, null: false
      t.timestamps
    end

    add_index :vendor_verification_reviews,
      :vendor_verification_application_id,
      unique: true,
      name: "idx_vendor_verification_reviews_one_decision"

    add_index :vendor_verification_reviews, :reviewed_by_id

    add_check_constraint :vendor_verification_reviews,
      "decision IN ('approved', 'rejected')",
      name: "vendor_verification_reviews_decision_check"

    add_check_constraint :vendor_verification_reviews,
      "decision <> 'rejected' OR (notes IS NOT NULL AND length(btrim(notes)) >= 10)",
      name: "vendor_verification_reviews_rejection_notes_check"

    add_foreign_key :vendor_verification_applications,
      :vendor_businesses, on_delete: :restrict

    add_foreign_key :vendor_verification_applications,
      :users, column: :submitted_by_id, on_delete: :restrict

    add_foreign_key :vendor_verification_documents,
      :vendor_verification_applications, on_delete: :restrict

    add_foreign_key :vendor_verification_documents,
      :users, column: :uploaded_by_id, on_delete: :restrict

    add_foreign_key :vendor_verification_reviews,
      :vendor_verification_applications, on_delete: :restrict

    add_foreign_key :vendor_verification_reviews,
      :users, column: :reviewed_by_id, on_delete: :restrict
  end
end
