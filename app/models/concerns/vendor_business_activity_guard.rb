module VendorBusinessActivityGuard
  extend ActiveSupport::Concern

  included do
    around_create :with_open_vendor_business_lock
  end

  private

  # The parent row lock is acquired inside the create transaction and remains
  # held until the dependent record has been inserted and the transaction ends.
  # Closure approval takes the same lock before checking obligations.
  def with_open_vendor_business_lock
    return yield if vendor_business.blank?

    vendor_business.with_lock do
      if vendor_business.status == "closed"
        errors.add(:vendor_business, "is closed and cannot accept new activity")
        throw(:abort)
      end

      yield
    end
  end
end
