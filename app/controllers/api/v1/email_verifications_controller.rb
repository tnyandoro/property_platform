require "digest"

module Api
  module V1
    class EmailVerificationsController < ApplicationController
      VERIFICATION_TOKEN_LIFETIME = 24.hours

      skip_before_action :authenticate_user!
      skip_before_action :require_management_workspace!

      def confirm
        raw_token = params[:token].to_s
        return invalid_token if raw_token.blank? || raw_token.length > 256

        digest = Digest::SHA256.hexdigest(raw_token)
        user = User.find_by(email_verification_token_digest: digest)
        return invalid_token unless user

        verified = false

        user.with_lock do
          sent_at = user.email_verification_sent_at
          current_digest = user.email_verification_token_digest

          next if user.email_verified_at.present?
          next unless sent_at.present? && current_digest.present?
          next if sent_at > Time.current
          next if sent_at < VERIFICATION_TOKEN_LIFETIME.ago

          verified = ActiveSupport::SecurityUtils.secure_compare(digest, current_digest)

          if verified
            user.update!(
              email_verified_at: Time.current,
              email_verification_token_digest: nil,
              email_verification_sent_at: nil
            )
          end
        end

        return invalid_token unless verified

        render json: {
          message: "Your email address has been verified. You can now sign in."
        }, status: :ok
      end

      def resend
        email = params[:email].to_s.strip.downcase
        return rate_limited unless resend_rate_limits_allowed?(email)

        user = if email.present? && email.length <= 255
          User.find_by(email: email)
        end

        if user && user.email_verified_at.nil? && email_delivery_configured?
          raw_token = SecureRandom.urlsafe_base64(32)
          encrypted_token = EmailVerificationTokenEncryptor.encrypt(raw_token)

          user.with_lock do
            if user.email_verified_at.nil?
              user.update!(
                email_verification_token_digest: Digest::SHA256.hexdigest(raw_token),
                email_verification_sent_at: Time.current
              )

              begin
                DeliverEmailVerificationJob.perform_later(user.id, encrypted_token)
              rescue StandardError => error
                Rails.logger.error("Email verification enqueue failed: #{error.class}")
              end
            end
          end
        end

        render json: {
          message: "If an unverified account exists for that email, verification instructions will be sent."
        }, status: :ok
      end

      private

      def invalid_token
        render json: {
          error: "This verification link is invalid or has expired. Request a new one."
        }, status: :unprocessable_entity
      end

      def email_delivery_configured?
        !Rails.env.production? || ENV["RESEND_API_KEY"].present?
      end

      def resend_rate_limits_allowed?(email)
        ip_allowed = PasswordResetRateLimiter.allowed?(
          scope: "email_verification_resend_ip",
          value: request.remote_ip,
          limit: 20,
          period: 15.minutes
        )

        email_allowed = PasswordResetRateLimiter.allowed?(
          scope: "email_verification_resend_email",
          value: email,
          limit: 5,
          period: 1.hour
        )

        ip_allowed && email_allowed
      end

      def rate_limited
        render json: {
          error: "Too many requests. Please try again later."
        }, status: :too_many_requests
      end
    end
  end
end
