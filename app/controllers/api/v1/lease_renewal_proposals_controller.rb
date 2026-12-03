module Api
  module V1
    class LeaseRenewalProposalsController < PropertyResourcesController
      include PropertyManagerAuthorization

      def create
        return unless authorize_active_property_manager

        lease = property.leases.find(params[:lease_id])
        attributes = params.require(:renewal_proposal).permit(
          :proposed_start_date,
          :proposed_end_date,
          :proposed_monthly_rent,
          :rent_currency,
          :proposed_terms,
          :expires_at,
          :document_id
        )

        proposal = LeaseRenewalProposal.create!(
          organization: current_organization,
          lease: lease,
          created_by: current_user,
          proposed_start_date: Date.parse(attributes[:proposed_start_date].to_s),
          proposed_end_date: Date.parse(attributes[:proposed_end_date].to_s),
          proposed_monthly_rent: attributes[:proposed_monthly_rent],
          rent_currency: attributes[:rent_currency].presence || lease.rent_currency,
          proposed_terms: attributes[:proposed_terms],
          expires_at: Time.iso8601(attributes[:expires_at].to_s),
          status: "offered",
          document: document_for(lease, attributes[:document_id])
        )

        TenantNotification.create!(
          organization: current_organization,
          tenant_profile: TenantProfile.joins(:party_account)
            .where(
              organization_id: current_organization.id,
              party_accounts: { party_id: lease.tenant_id, status: "verified" }
            ).first!,
          lease_renewal_proposal: proposal,
          notification_type: "lease_renewal_proposal",
          title: "Lease renewal proposal",
          body: "A renewal proposal is ready for your review."
        )

        render json: {
          id: proposal.id,
          lease_id: proposal.lease_id,
          status: proposal.status,
          proposed_start_date: proposal.proposed_start_date,
          proposed_end_date: proposal.proposed_end_date,
          proposed_rent: {
            amount: proposal.proposed_monthly_rent,
            currency: proposal.rent_currency
          },
          expires_at: proposal.expires_at
        }, status: :created
      rescue Date::Error, ArgumentError, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound => error
        message = error.respond_to?(:record) ? error.record.errors.full_messages : [ error.message ]
        render json: { errors: Array(message) }, status: :unprocessable_entity
      end

      private

      def document_for(lease, document_id)
        return nil if document_id.blank?

        Document.where(
          organization_id: current_organization.id,
          lease_id: lease.id,
          visibility: "tenant_visible"
        ).find(document_id)
      end
    end
  end
end
