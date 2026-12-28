module OrganizationVendorRelationships
  class Manage
    class InvalidStateError < StandardError; end

    def self.create!(organization:, vendor_business:, actor:, notes: nil)
      organization.with_lock do
        organization.organization_vendor_relationships.create!(
          vendor_business: vendor_business,
          created_by: actor,
          notes: notes,
          status: "pending"
        )
      end
    end

    def self.activate!(relationship:)
      transition!(
        relationship: relationship,
        from: "pending",
        to: "active",
        attributes: { activated_at: Time.current }
      )
    end

    def self.suspend!(relationship:)
      transition!(
        relationship: relationship,
        from: "active",
        to: "suspended"
      )
    end

    def self.reactivate!(relationship:)
      transition!(
        relationship: relationship,
        from: "suspended",
        to: "active"
      )
    end

    def self.terminate!(relationship:)
      transition!(
        relationship: relationship,
        from: %w[pending active suspended],
        to: "terminated",
        attributes: { terminated_at: Time.current }
      )
    end

    def self.transition!(relationship:, from:, to:, attributes: {})
      relationship.with_lock do
        allowed_sources = Array(from)

        unless allowed_sources.include?(relationship.status)
          raise InvalidStateError,
                "Cannot transition relationship from #{relationship.status} to #{to}"
        end

        relationship.update!(attributes.merge(status: to))
        relationship
      end
    end

    private_class_method :transition!
  end
end
