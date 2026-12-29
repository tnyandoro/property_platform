module VendorBusinessActivityGuard
  extend ActiveSupport::Concern

  included do
    before_create :lock_open_vendor_business
  end

  private

  # Active Record wraps create callbacks and the INSERT in one transaction.
  # Acquiring the parent row lock here keeps it held until that transaction
  # commits, matching the lock used by closure approval.
  def lock_open_vendor_business
    return if vendor_business.blank?

    vendor_business.lock!

    return unless vendor_business.status == "closed"

    errors.add(:vendor_business, "is closed and cannot accept new activity")
    throw(:abort)
  end
end
