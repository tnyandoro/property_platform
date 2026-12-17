module Api
  module V1
    class RegistrationsController < ApplicationController
      skip_before_action :authenticate_user!
      skip_before_action :require_management_workspace!

      rescue_from ActionController::ParameterMissing do |error|
        render json: { error: error.message }, status: :bad_request
      end

      def create
        attributes = registration_params

        unless ip_rate_limit_allowed?
          return rate_limited
        end

        unless email_rate_limit_allowed?(attributes[:email])
          return rate_limited
        end

        result = OrganizationRegistration.call(**attributes)

        render json: {
          token: issue_token(
            result.user,
            organization: result.organization,
            workspace: "management",
            membership: result.membership
          ),
          user: {
            id: result.user.id,
            email: result.user.email,
            first_name: result.user.first_name,
            last_name: result.user.last_name,
            organization_id: result.organization.id,
            workspace: "management",
            membership_id: result.membership.id,
            membership_role: result.membership.role
          },
          organization: {
            id: result.organization.id,
            name: result.organization.name
          },
          subscription: {
            plan_code: result.subscription.plan_code,
            status: result.subscription.status,
            trial_started_at: result.subscription.trial_started_at,
            trial_ends_at: result.subscription.trial_ends_at,
            price_cents: result.subscription.price_cents,
            currency: result.subscription.currency,
            billing_interval: result.subscription.billing_interval
          }
        }, status: :created
      rescue ArgumentError => error
        render json: { error: error.message }, status: :unprocessable_entity
      rescue ActiveRecord::RecordInvalid => error
        render json: {
          error: "Registration could not be completed.",
          errors: error.record.errors.full_messages
        }, status: :unprocessable_entity
      rescue ActiveRecord::RecordNotUnique
        render json: {
          error: "An account or organisation with these details already exists."
        }, status: :unprocessable_entity
      end

      private

      def registration_params
        organization = params.require(:organization).permit(:name)
        administrator = params.require(:administrator).permit(
          :first_name,
          :last_name,
          :email,
          :password,
          :password_confirmation
        )

        {
          organization_name: organization.require(:name),
          first_name: administrator.require(:first_name),
          last_name: administrator.require(:last_name),
          email: administrator.require(:email),
          password: administrator.require(:password),
          password_confirmation: administrator.require(:password_confirmation),
          plan_code: params.require(:plan_code)
        }
      end

      def ip_rate_limit_allowed?
        PasswordResetRateLimiter.allowed?(
          scope: "registration_ip",
          value: request.remote_ip,
          limit: 20,
          period: 15.minutes
        )
      end

      def email_rate_limit_allowed?(email)
        PasswordResetRateLimiter.allowed?(
          scope: "registration_email",
          value: email.to_s.strip.downcase,
          limit: 5,
          period: 1.hour
        )
      end

      def rate_limited
        render json: {
          error: "Too many registration attempts. Please try again later."
        }, status: :too_many_requests
      end
    end
  end
end
