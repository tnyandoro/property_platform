class VendorServiceCategory < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :service_category

  validates :service_category_id, uniqueness: { scope: :vendor_business_id }
end
