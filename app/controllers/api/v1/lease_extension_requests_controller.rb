module Api
  module V1
    class LeaseExtensionRequestsController < PropertyResourcesController
      include PropertyManagerAuthorization

      before_action :set_lease
      before_action :set_extension_request, only: %i[reject create_proposal]

      def index
        return unless authorize_extension_manager

        requests = @lease.extension_requests
          .where(organization_id: current_organization.id)
          .includes(tenant_profile: { party_account: :user }, requested_by: [])
          .order(created_at: :desc)

        render json: requests.map { |request| extension_request_payload(request) }
      end

      def reject
        return unless authorize_extension_manager

        notification = nil
        @extension_request.with_lock do
          return render_unavailable unless @extension_request.status == "pending"

          @extension_request.update!(
            status: "rejected",
            responded_by: current_user,
            responded_at: Time.current,
            response_notes: params[:response_notes]
          )
          notification = build_tenant_notification(
            @extension_request,
            "Your lease extension request was declined."
          )
          notification.save!
        end

        render json: extension_request_payload(@extension_request)
      rescue ActiveRecord::RecordInvalid => error
        render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
      end

      def create_proposal
        return unless authorize_extension_manager

        attributes = params.require(:renewal_proposal).permit(
          :proposed_start_date, :proposed_end_date, :proposed_monthly_rent,
          :rent_currency, :proposed_terms, :expires_at, :document_id
        )

        proposal = nil
        @extension_request.with_lock do
          return render_unavailable unless @extension_request.status == "pending"

          proposal = LeaseRenewalProposal.create!(
            organization: current_organization,
            lease: @lease,
            created_by: current_user,
            proposed_start_date: Date.iso8601(attributes[:proposed_start_date].to_s),
            proposed_end_date: Date.iso8601(attributes[:proposed_end_date].to_s),
            proposed_monthly_rent: attributes[:proposed_monthly_rent],
            rent_currency: attributes[:rent_currency].presence || @lease.rent_currency,
            proposed_terms: attributes[:proposed_terms],
            expires_at: Time.iso8601(attributes[:expires_at].to_s),
            status: "offered",
            document: shared_document(attributes[:document_id])
          )

          @extension_request.update!(
            status: "proposal_created",
            responded_by: current_user,
            responded_at: Time.current,
            response_notes: params[:response_notes],
            lease_renewal_proposal: proposal
          )
          build_tenant_notification(
            @extension_request,
            "A renewal proposal is ready for your review.",
            proposal: proposal
          ).save!
        end

        render json: {
          extension_request: extension_request_payload(@extension_request),
          renewal_proposal: {
            id: proposal.id,
            status: proposal.status,
            proposed_start_date: proposal.proposed_start_date,
            proposed_end_date: proposal.proposed_end_date,
            proposed_monthly_rent: proposal.proposed_monthly_rent,
            rent_currency: proposal.rent_currency,
            expires_at: proposal.expires_at
          }
        }, status: :created
      rescue Date::Error, ArgumentError, ActiveRecord::RecordInvalid => error
        message = error.respond_to?(:record) ? error.record.errors.full_messages : [ error.message ]
        render json: { errors: Array(message) }, status: :unprocessable_entity
      end

      private

      def authorize_extension_manager
        return true if current_user.authorized_for_property?(@lease.property, "propose_lease_renewals")

        render json: { error: "You are not authorised to review lease extension requests for this property." },
          status: :forbidden
        false
      end

      def set_lease
        @lease = property.leases.where(organization_id: current_organization.id).find(params[:lease_id])
      end

      def set_extension_request
        @extension_request = @lease.extension_requests
          .where(organization_id: current_organization.id)
          .includes(:tenant_profile, :requested_by)
          .find(params[:extension_request_id])
      end

      def shared_document(document_id)
        return nil if document_id.blank?

        Document.where(
          organization_id: current_organization.id,
          lease_id: @lease.id,
          visibility: "tenant_visible"
        ).find(document_id)
      end

      def build_tenant_notification(request, body, proposal: nil)
        TenantNotification.new(
          organization: current_organization,
          tenant_profile: request.tenant_profile,
          lease_extension_request: proposal ? nil : request,
          lease_renewal_proposal: proposal,
          notification_type: proposal ? "lease_renewal_proposal" : "lease_extension_request",
          title: proposal ? "Lease renewal proposal" : "Lease extension request update",
          body: body
        )
      end

      def extension_request_payload(request)
        tenant = request.tenant_profile.user
        {
          id: request.id,
          lease_id: request.lease_id,
          tenant_name: [ tenant.first_name, tenant.last_name ].compact.join(" "),
          requested_end_date: request.requested_end_date,
          message: request.message,
          status: request.status,
          created_at: request.created_at,
          responded_at: request.responded_at,
          response_notes: request.response_notes,
          renewal_proposal_id: request.lease_renewal_proposal_id
        }
      end

      def render_unavailable
        render json: { error: "This extension request has already been reviewed." }, status: :conflict
      end
    end
  end
end
