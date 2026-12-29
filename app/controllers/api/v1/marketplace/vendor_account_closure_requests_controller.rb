module Api
  module V1
    module Marketplace
      class VendorAccountClosureRequestsController < Api::V1::ApplicationController
        include VendorWorkspaceAuthorization

        skip_before_action :require_management_workspace!
        before_action :set_current_vendor_membership
        before_action :require_owner!

        def show
          request = @vendor_business.vendor_account_closure_requests.recent.first
          return render json: { data: nil } unless request

          render json: { data: serialize(request) }
        end

        def create
          result = nil
          @vendor_business.with_lock do
            if @vendor_business.status == "closed"
              return render json: { error: "This vendor business is already closed" }, status: :conflict
            end

            if @vendor_business.vendor_account_closure_requests.pending.exists?
              return render json: { error: "A closure request is already pending" }, status: :conflict
            end

            result = @vendor_business.vendor_account_closure_requests.create!(
              requested_by: current_user,
              reason: params.require(:reason)
            )
          end

          render json: { data: serialize(result) }, status: :created
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        rescue ActiveRecord::RecordNotUnique
          render json: { error: "A closure request is already pending" }, status: :conflict
        end

        def withdraw
          request = @vendor_business.vendor_account_closure_requests.pending.find(params[:id])
          request.withdraw!(actor: current_user)
          render json: { data: serialize(request.reload) }
        rescue ActiveRecord::RecordInvalid
          render json: { error: "Only a pending closure request can be withdrawn" }, status: :conflict
        rescue ActiveRecord::RecordNotFound
          render json: { error: "Pending closure request not found or you are not its requester" }, status: :not_found
        end

        private

        def require_owner!
          return if @vendor_membership&.owner?

          render json: { error: "Active vendor owner access required" }, status: :forbidden
        end

        def serialize(request)
          {
            id: request.id,
            vendor_business_id: request.vendor_business_id,
            status: request.status,
            reason: request.reason,
            review_notes: request.review_notes,
            requested_by_id: request.requested_by_id,
            reviewed_by_id: request.reviewed_by_id,
            reviewed_at: request.reviewed_at,
            withdrawn_at: request.withdrawn_at,
            created_at: request.created_at,
            blockers: request.status == "pending" ? request.blockers : []
          }
        end
      end
    end
  end
end
