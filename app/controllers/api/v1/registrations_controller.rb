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

        return rate_limited unless ip_rate_limit_allowed?
        return rate_limited unless email_rate_limit_allowed?(attributes[:email])

        unless email_delivery_configured?
          return render json: {
            error: "Registration is temporarily unavailable. Please try again later."
          }, status: :service_unavailable
        end

        prepared_delivery = EmailVerificationDelivery.prepare
        result = OrganizationRegistration.call(
          **attributes,
          email_verification_token_digest: prepared_delivery.digest,
          email_verification_sent_at: prepared_delivery.sent_at
        )
        delivery = EmailVerificationDelivery.enqueue(
          user: result.user,
          encrypted_token: prepared_delivery.encrypted_token
        )

        render json: {
          message: registration_message(delivery),
          email: result.user.email,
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

      def registration_message(delivery)
        if delivery.enqueued?
          "Registration received. Check your email for verification instructions."
        else
          "Registration received, but verification email delivery could not be scheduled. Please request a new verification email."
        end
      end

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

      def email_delivery_configured?
        !Rails.env.production? || ENV["RESEND_API_KEY"].present?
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
