module Api
  module V1
    module Marketplace
      class VendorNotificationPreferencesController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!

        before_action :set_vendor_membership

        def update
          unless params.key?(:email_enquiry_notifications) &&
              [ true, false ].include?(params[:email_enquiry_notifications])
            return render json: {
              error: "email_enquiry_notifications must be true or false."
            }, status: :unprocessable_entity
          end

          @vendor_membership.update!(email_enquiry_notifications: params[:email_enquiry_notifications])
          render json: {
            data: {
              vendor_business_id: @vendor_membership.vendor_business_id,
              email_enquiry_notifications: @vendor_membership.email_enquiry_notifications
            }
          }
        end

        private

        def set_vendor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @vendor_membership = current_user.vendor_memberships.active.find_by(
            vendor_business_id: params[:vendor_business_id]
          )
          return if @vendor_membership

          render json: { error: "Not authorized" }, status: :forbidden
        end
      end
    end
  end
end
