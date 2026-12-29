module Api
  module V1
    module Marketplace
      class VendorRegistrationsController < Api::V1::ApplicationController
        skip_before_action :authenticate_user!
        skip_before_action :require_management_workspace!

        def create
          attributes = registration_params
          return rate_limited unless rate_limits_allowed?(attributes[:email])

          unless email_delivery_configured?
            return render json: {
              error: "Registration is temporarily unavailable. Please try again later."
            }, status: :service_unavailable
          end

          prepared_delivery = EmailVerificationDelivery.prepare
          result = VendorRegistration.call(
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
            vendor_business: {
              id: result.vendor_business.id,
              name: result.vendor_business.business_name,
              slug: result.vendor_business.slug,
              status: result.vendor_business.status
            }
          }, status: :created
        rescue ArgumentError => error
          render json: { error: error.message }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: {
            error: "Vendor registration could not be completed.",
            errors: error.record.errors.full_messages
          }, status: :unprocessable_entity
        rescue ActiveRecord::RecordNotUnique
          render json: { error: "An account or vendor business with these details already exists." },
            status: :unprocessable_entity
        end

        private

        def registration_message(delivery)
          if delivery.enqueued?
            "Vendor registration received. Check your email for verification instructions."
          else
            "Vendor registration received, but verification email delivery could not be scheduled. Please request a new verification email."
          end
        end

        def registration_params
          params.require(:owner).permit(:first_name, :last_name, :email, :password, :password_confirmation)
            .to_h.symbolize_keys
            .merge(
              **params.require(:business).permit(
                :business_name, :legal_name, :business_type, :registration_number,
                :registration_country_iso_code, :country_iso_code, :contact_email,
                :contact_phone, :website_url, :description
              ).to_h.symbolize_keys
            )
        end

        def email_delivery_configured?
          !Rails.env.production? || ENV["RESEND_API_KEY"].present?
        end

        def rate_limits_allowed?(email)
          ip_allowed = PasswordResetRateLimiter.allowed?(
            scope: "vendor_registration_ip", value: request.remote_ip,
            limit: 20, period: 15.minutes
          )
          email_allowed = PasswordResetRateLimiter.allowed?(
            scope: "vendor_registration_email", value: email.to_s.strip.downcase,
            limit: 5, period: 1.hour
          )
          ip_allowed && email_allowed
        end

        def rate_limited
          render json: { error: "Too many registration attempts. Please try again later." },
            status: :too_many_requests
        end
      end
    end
  end
end
