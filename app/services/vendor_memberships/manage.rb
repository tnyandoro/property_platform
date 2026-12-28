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

    def self.add_or_reactivate!(
      vendor_business:, actor:, attributes:, required_role: nil
    )
      vendor_business.with_lock do
        actor_membership = authorize_actor!(
          vendor_business, actor, required_role
        ) if required_role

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

        yield membership, event_type, actor_membership if block_given?
        membership
      end
    end

    def self.update!(
      membership:, attributes: nil, actor: nil, required_role: nil
    )
      business = membership.vendor_business

      business.with_lock do
        membership.reload

        actor_membership = authorize_actor!(
          business, actor, required_role
        ) if required_role

        previous_attributes = membership.attributes

        membership.update!(attributes) if attributes
        yield membership, previous_attributes, actor_membership if block_given?

        membership
      end
    end

    def self.revoke!(
      membership:, actor: nil, required_role: nil, &block
    )
      update!(
        membership: membership,
        attributes: block ? nil : { status: "revoked" },
        actor: actor,
        required_role: required_role,
        &block
      )
    end

    def self.authorize_actor!(vendor_business, actor, required_role)
      actor_membership = vendor_business.vendor_memberships.active.find_by(
        user_id: actor&.id
      )

      allowed = case required_role
      when :owner
        actor_membership&.role == "owner"
      when :manager
        %w[owner manager].include?(actor_membership&.role)
      else
        false
      end

      raise ForbiddenError unless allowed

      actor_membership
    end

    private_class_method :authorize_actor!
  end
end