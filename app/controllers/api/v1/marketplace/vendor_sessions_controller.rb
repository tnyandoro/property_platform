module Api
  module V1
    module Marketplace
      class VendorSessionsController < Api::V1::ApplicationController
        skip_before_action :authenticate_user!
        skip_before_action :require_management_workspace!

        def create
          user = User.find_by(email: params[:email].to_s.strip.downcase)
          return invalid_login unless user&.authenticate(params[:password].to_s)
          return email_verification_required unless user.email_verified_at.present?

          memberships = user.vendor_memberships.active
            .includes(:vendor_business)
            .where(vendor_businesses: { status: %w[pending verified] })
            .order(:created_at, :id)
          memberships = memberships.where(vendor_business_id: params[:vendor_business_id]) if params[:vendor_business_id].present?
          membership = memberships.first
          return invalid_login unless membership

          render json: {
            token: issue_vendor_token(user, membership),
            user: {
              id: user.id,
              email: user.email,
              first_name: user.first_name,
              last_name: user.last_name,
              workspace: "vendor"
            },
            vendor_business: {
              id: membership.vendor_business.id,
              name: membership.vendor_business.business_name,
              slug: membership.vendor_business.slug,
              status: membership.vendor_business.status,
              role: membership.role
            }
          }, status: :created
        end

        private

        def invalid_login
          render json: { error: "Invalid email, password, or vendor access" }, status: :unauthorized
        end

        def email_verification_required
          render json: {
            error: "Please verify your email address before signing in.",
            code: "email_verification_required"
          }, status: :forbidden
        end
      end
    end
  end
end
