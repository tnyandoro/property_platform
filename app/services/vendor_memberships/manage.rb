module VendorMemberships
  class Manage
    def self.create!(vendor_business:, actor:, attributes:)
      vendor_business.with_lock do
        vendor_business.vendor_memberships.create!(
          attributes.merge(added_by: actor)
        )
      end
    end

    def self.update!(membership:, attributes:)
      membership.vendor_business.with_lock do
        membership.reload
        membership.update!(attributes)
      end
    end

    def self.revoke!(membership:)
      update!(membership: membership, attributes: { status: "revoked" })
    end
  end
end
