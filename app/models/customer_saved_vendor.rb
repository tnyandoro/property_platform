class CustomerSavedVendor < ApplicationRecord
  belongs_to :user
  belongs_to :vendor_business

  validates :vendor_business_id, uniqueness: { scope: :user_id }
end
