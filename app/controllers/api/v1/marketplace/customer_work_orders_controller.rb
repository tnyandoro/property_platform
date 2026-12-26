module Api
  module V1
    module Marketplace
      class CustomerWorkOrdersController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!

        def index
          memberships = current_user.organization_memberships.active
          organization_ids = memberships.select(:organization_id)

          work_orders = VendorWorkOrder
            .joins(:vendor_enquiry, :vendor_business, vendor_quote: :currency)
            .where(
              "vendor_enquiries.user_id = :user_id OR vendor_enquiries.organization_id IN (:organization_ids)",
              user_id: current_user.id,
              organization_ids: organization_ids
            )
            .includes(:vendor_business, :vendor_quote, vendor_enquiry: [ :property, :organization ],
                      vendor_quote: :currency)
            .recent

          accessible_work_orders = work_orders.select { |work_order| customer_can_view?(work_order.vendor_enquiry) }

          render json: { data: accessible_work_orders.map { |work_order| serialize_work_order(work_order) } }
        end

        private

        def customer_can_view?(enquiry)
          return false unless enquiry.user_id == current_user.id ||
                              (enquiry.organization_id.present? &&
                               current_user.organization_memberships.active.exists?(organization_id: enquiry.organization_id))
          return true unless enquiry.property_id.present?

          current_user.authorized_for_property?(enquiry.property, "view_owner_portfolio")
        end

        def serialize_work_order(work_order)
          quote = work_order.vendor_quote
          enquiry = work_order.vendor_enquiry
          {
            id: work_order.id,
            subject: enquiry.subject,
            vendor: {
              id: work_order.vendor_business_id,
              name: work_order.vendor_business.business_name
            },
            property: enquiry.property && {
              id: enquiry.property_id,
              name: enquiry.property.name
            },
            quote: {
              amount_minor_units: quote.amount_minor_units,
              currency: {
                code: quote.currency.code,
                symbol: quote.currency.symbol,
                decimal_places: quote.currency.decimal_places
              }
            },
            status: work_order.status,
            scheduled_for: work_order.scheduled_for,
            started_at: work_order.started_at,
            completed_at: work_order.completed_at,
            cancelled_at: work_order.cancelled_at,
            completion_note: work_order.completion_note,
            created_at: work_order.created_at
          }
        end
      end
    end
  end
end
