module Api
  module V1
    module Platform
      class VendorAccountClosureRequestsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :require_platform_administrator!
        before_action :set_closure_request, only: %i[show approve reject]

        def index
          requests = VendorAccountClosureRequest.pending
            .includes(:vendor_business, :requested_by)
            .order(:created_at, :id)

          render json: { data: requests.map { |request| serialize(request) } }
        end

        def show
          render json: { data: serialize(@closure_request) }
        end

        def approve
          result = nil
          @closure_request.vendor_business.with_lock do
            @closure_request.with_lock do
              @closure_request.reload
              return pending_request_conflict unless @closure_request.status == "pending"

              blockers = VendorAccountClosureEligibility.new(@closure_request.vendor_business).blockers
              if blockers.any?
                return render json: {
                  error: "Outstanding obligations must be resolved before closure",
                  code: "closure_blocked",
                  blockers: blockers
                }, status: :unprocessable_entity
              end

              now = Time.current
              @closure_request.vendor_business.update!(status: "closed", closed_at: now)
              @closure_request.update!(
                status: "approved",
                reviewed_by: current_user,
                reviewed_at: now,
                review_notes: params[:review_notes].to_s.strip.presence
              )
              result = @closure_request
            end
          end

          render json: { data: serialize(result) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def reject
          notes = params[:review_notes].to_s.strip
          if notes.length < VendorAccountClosureRequest::MIN_REASON_LENGTH ||
              notes.length > VendorAccountClosureRequest::MAX_REVIEW_NOTES_LENGTH
            return render json: {
              errors: ["A rejection explanation of 10 to 2000 characters is required"]
            }, status: :unprocessable_entity
          end

          @closure_request.with_lock do
            return pending_request_conflict unless @closure_request.status == "pending"

            @closure_request.update!(
              status: "rejected",
              reviewed_by: current_user,
              reviewed_at: Time.current,
              review_notes: notes
            )
          end

          render json: { data: serialize(@closure_request.reload) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        private

        def require_platform_administrator!
          return if Current.workspace == "management" && current_user&.platform_administrator?

          render json: { error: "Platform administrator access required" }, status: :forbidden
        end

        def set_closure_request
          @closure_request = VendorAccountClosureRequest.includes(:vendor_business, :requested_by)
            .find(params[:id])
        end

        def pending_request_conflict
          render json: { error: "Only pending closure requests can be reviewed" }, status: :conflict
        end

        def serialize(request)
          {
            id: request.id,
            status: request.status,
            reason: request.reason,
            review_notes: request.review_notes,
            requested_at: request.created_at,
            requested_by: {
              id: request.requested_by.id,
              email: request.requested_by.email
            },
            vendor_business: {
              id: request.vendor_business.id,
              name: request.vendor_business.business_name,
              slug: request.vendor_business.slug,
              status: request.vendor_business.status
            },
            blockers: request.status == "pending" ? request.blockers : [],
            reviewed_by_id: request.reviewed_by_id,
            reviewed_at: request.reviewed_at
          }
        end
      end
    end
  end
end
