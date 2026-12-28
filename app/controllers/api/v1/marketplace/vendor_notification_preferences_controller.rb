module Api
  module V1
    module Marketplace
      class VendorNotificationPreferencesController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_vendor_membership

        def update
          preference_keys = %i[email_enquiry_notifications email_appointment_notifications]
          supplied_keys = preference_keys.select { |key| params.key?(key) }
          unless supplied_keys.one? && [ true, false ].include?(params[supplied_keys.first])
            return render json: {
              error: "Provide exactly one supported notification preference as true or false."
            }, status: :unprocessable_entity
          end

          updated = @vendor_membership.with_lock do
            if @vendor_membership.active?
              @vendor_membership.update!(supplied_keys.first => params[supplied_keys.first])
              true
            else
              false
            end
          end

          unless updated
            return render json: { error: "Not authorized" }, status: :forbidden
          end

          render json: {
            data: {
              vendor_business_id: @vendor_membership.vendor_business_id,
              email_enquiry_notifications: @vendor_membership.email_enquiry_notifications,
              email_appointment_notifications: @vendor_membership.email_appointment_notifications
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
