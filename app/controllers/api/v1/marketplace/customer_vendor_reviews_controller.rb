module Api
  module V1
    module Marketplace
      class CustomerVendorReviewsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!

        def create
          work_order = customer_work_orders
          review = nil
          work_order.with_lock do
            unless work_order.customer_responses.exists?(user_id: current_user.id, response_type: "confirmed")
              return render json: { error: "Confirm completion before reviewing this vendor." }, status: :conflict
            end

            review = VendorReview.create!(
              vendor_work_order: work_order,
              vendor_business: work_order.vendor_business,
              user: current_user,
              rating: review_params[:rating],
              comment: review_params[:comment]
            )
          end

          render json: { data: serialize_review(review) }, status: :created
        rescue ActionController::ParameterMissing
          render json: { error: "A rating from 1 to 5 is required." }, status: :bad_request
        rescue ActiveRecord::RecordNotUnique
          render json: { error: "This work order has already been reviewed." }, status: :conflict
        rescue ActiveRecord::RecordInvalid => error
          if error.record.errors.details[:vendor_work_order_id].any? { |detail| detail[:error] == :taken }
            render json: { error: "This work order has already been reviewed." }, status: :conflict
          else
            render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
          end
        end

        private

        def customer_work_orders
          memberships = current_user.organization_memberships.active
          organization_ids = memberships.select(:organization_id)
          work_orders = VendorWorkOrder
            .joins(:vendor_enquiry)
            .where(
              "vendor_enquiries.user_id = :user_id OR vendor_enquiries.organization_id IN (:organization_ids)",
              user_id: current_user.id,
              organization_ids: organization_ids
            )
          accessible_ids = work_orders.includes(vendor_enquiry: :property).select do |order|
            enquiry = order.vendor_enquiry
            customer = enquiry.user_id == current_user.id ||
              (enquiry.organization_id.present? &&
               current_user.organization_memberships.active.exists?(organization_id: enquiry.organization_id))
            customer && (!enquiry.property_id.present? ||
              current_user.authorized_for_property?(enquiry.property, "view_owner_portfolio"))
          end.map(&:id)
          VendorWorkOrder.where(id: accessible_ids).find(params[:work_order_id])
        end

        def review_params
          params.require(:review).permit(:rating, :comment)
        end

        def serialize_review(review)
          {
            id: review.id,
            work_order_id: review.vendor_work_order_id,
            vendor_business_id: review.vendor_business_id,
            rating: review.rating,
            comment: review.comment,
            created_at: review.created_at
          }
        end
      end
    end
  end
end
