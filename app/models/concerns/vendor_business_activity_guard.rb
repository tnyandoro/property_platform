module VendorBusinessActivityGuard
  extend ActiveSupport::Concern

  included do
    validate :vendor_business_must_not_be_closed, on: :create
  end

  private

  # The parent row lock is held until the record's create transaction commits.
  # Closure approval takes the same lock before checking obligations, preventing
  # new dependent activity from slipping in after the final eligibility check.
  def vendor_business_must_not_be_closed
    return if vendor_business.blank?

    vendor_business.with_lock do
      if vendor_business.status == "closed"
        errors.add(:vendor_business, "is closed and cannot accept new activity")
      end
    end
  end
end
