module Api
  module V1
    module Marketplace
      class VendorWorkOrdersController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_vendor_membership
        before_action :set_work_order, only: %i[update start complete cancel]

        def index
          return render_forbidden unless manager?

          work_orders = @vendor_membership.vendor_business.vendor_work_orders
            .includes(:vendor_quote, :vendor_enquiry, :customer_responses).recent
          render json: { data: work_orders.map { |work_order| serialize_work_order(work_order) } }
        end

        def update
          return render_forbidden unless manager?
          return render_conflict unless @work_order.status == "scheduled"

          if @work_order.update(work_order_params)
            render json: { data: serialize_work_order(@work_order) }
          else
            render json: { errors: @work_order.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def start
          return render_forbidden unless manager?

          @work_order.start!
          render json: { data: serialize_work_order(@work_order) }
        rescue ActiveRecord::RecordInvalid => error
          render_invalid(error)
        end

        def complete
          return render_forbidden unless manager?

          @work_order.complete!(note: params[:completion_note])
          render json: { data: serialize_work_order(@work_order) }
        rescue ActiveRecord::RecordInvalid => error
          render_invalid(error)
        end

        def cancel
          return render_forbidden unless manager?

          @work_order.cancel!
          render json: { data: serialize_work_order(@work_order) }
        rescue ActiveRecord::RecordInvalid => error
          render_invalid(error)
        end

        private

        def set_vendor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @vendor_membership = current_user.vendor_memberships.active
            .includes(:vendor_business).find_by(vendor_business_id: params[:vendor_business_id])
          render_forbidden unless @vendor_membership
        end

        def set_work_order
          @work_order = @vendor_membership.vendor_business.vendor_work_orders.find(params[:id])
        end

        def work_order_params
          params.permit(:scheduled_for)
        end

        def manager?
          %w[owner manager].include?(@vendor_membership.role)
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end

        def render_conflict
          render json: { error: "Only scheduled work orders can be rescheduled." }, status: :conflict
        end

        def render_invalid(error)
          render json: { errors: error.record.errors.full_messages.presence || [ error.message ] },
                 status: :unprocessable_entity
        end

        def serialize_work_order(work_order)
          {
            id: work_order.id,
            vendor_quote_id: work_order.vendor_quote_id,
            vendor_enquiry_id: work_order.vendor_enquiry_id,
            subject: work_order.vendor_enquiry.subject,
            status: work_order.status,
            scheduled_for: work_order.scheduled_for,
            started_at: work_order.started_at,
            completed_at: work_order.completed_at,
            cancelled_at: work_order.cancelled_at,
            completion_note: work_order.completion_note,
            customer_responses: work_order.customer_responses.chronological.map do |response|
              {
                id: response.id,
                response_type: response.response_type,
                note: response.note,
                responded_at: response.created_at,
                responded_by: response.user_id
              }
            end,
            created_at: work_order.created_at
          }
        end
      end
    end
  end
end
