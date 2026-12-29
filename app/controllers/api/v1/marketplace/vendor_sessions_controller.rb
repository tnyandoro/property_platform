
module Api
  module V1
    module Marketplace
      class VendorSessionsController < Api::V1::ApplicationController
        skip_before_action :authenticate_user!
        skip_before_action :require_management_workspace!

        def create
          return rate_limited unless rate_limits_allowed?

          user = User.find_by(email: params[:email].to_s.strip.downcase)
          return invalid_login unless user

          user.with_lock do
            unless user.authenticate(params[:password].to_s)
              next invalid_login
            end

            unless user.email_verified_at.present?
              next email_verification_required
            end

            memberships = user.vendor_memberships.active
              .includes(:vendor_business)
              .where(vendor_businesses: { status: %w[pending verified rejected] })
              .order(:created_at, :id)

            if params[:vendor_business_id].present?
              memberships = memberships.where(
                vendor_business_id: params[:vendor_business_id]
              )
            end

            membership = memberships.first
            next invalid_login unless membership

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
        end

        private

        def rate_limits_allowed?
          ip_allowed = PasswordResetRateLimiter.allowed?(
            scope: "vendor_login_ip",
            value: request.remote_ip,
            limit: 10,
            period: 15.minutes
          )

          email_allowed = PasswordResetRateLimiter.allowed?(
            scope: "vendor_login_email",
            value: params[:email].to_s.strip.downcase,
            limit: 5,
            period: 1.hour
          )

          ip_allowed && email_allowed
        end

        def rate_limited
          response.set_header("Retry-After", "3600")
          render json: {
            error: "Too many sign-in attempts. Please try again later.",
            code: "rate_limited"
          }, status: :too_many_requests
        end

        def invalid_login
          render json: {
            error: "Invalid email, password, or vendor access"
          }, status: :unauthorized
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
