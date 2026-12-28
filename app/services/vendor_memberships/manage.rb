module VendorMemberships
  class Manage
    class ForbiddenError < StandardError; end
    class InvalidStateError < StandardError; end
    def self.create!(vendor_business:, actor:, attributes:)
      vendor_business.with_lock do
        vendor_business.vendor_memberships.create!(
          attributes.merge(added_by: actor)
        )
      end
    end

    def self.add_or_reactivate!(vendor_business:, actor:, attributes:)
      vendor_business.with_lock do
        user = attributes.fetch(:user)
        membership = vendor_business.vendor_memberships.find_by(user: user)
        event_type = membership ? "member_reactivated" : "member_added"

        if membership&.active?
          membership.errors.add(:base, "This account already has active access.")
          raise ActiveRecord::RecordInvalid, membership
        end

        if membership
          membership.update!(
            attributes.except(:user).merge(
              status: "active",
              added_by: actor
            )
          )
        else
          membership = vendor_business.vendor_memberships.create!(
            attributes.merge(status: "active", added_by: actor)
          )
        end

        yield membership, event_type if block_given?
        membership
      end
    end

    def self.update!(membership:, attributes: nil)
      membership.vendor_business.with_lock do
        membership.reload
        previous_attributes = membership.attributes

        membership.update!(attributes) if attributes
        yield membership, previous_attributes if block_given?

        membership
      end
    end

    def self.revoke!(membership:, &block)
      update!(
        membership: membership,
        attributes: block ? nil : { status: "revoked" },
        &block
      )
    end
  end
end
