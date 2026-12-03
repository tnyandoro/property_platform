module Api
  module V1
    module Tenant
      class LeaseExtensionRequestsController < BaseController
        def create
          lease = eligible_leases.find(params[:lease_id])
          attributes = params.require(:extension_request).permit(:requested_end_date, :message)
          requested_end_date = Date.parse(attributes[:requested_end_date].to_s)

          request = LeaseExtensionRequest.create!(
            organization: current_organization,
            lease: lease,
            tenant_profile: @tenant_profile,
            requested_by: current_user,
            requested_end_date: requested_end_date,
            message: attributes[:message]
          )

          render json: {
            id: request.id,
            lease_id: request.lease_id,
            requested_end_date: request.requested_end_date,
            status: request.status,
            message: request.message
          }, status: :created
        rescue Date::Error
          render json: { error: "A valid requested_end_date is required." }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end
      end
    end
  end
end
