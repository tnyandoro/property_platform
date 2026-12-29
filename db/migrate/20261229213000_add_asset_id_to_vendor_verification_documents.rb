class AddAssetIdToVendorVerificationDocuments < ActiveRecord::Migration[8.1]
  def change
    add_column :vendor_verification_documents, :asset_id, :string, null: false
    add_index :vendor_verification_documents, :asset_id, unique: true
  end
end
