module Api
  module V1
    class PasswordResetsController < ApplicationController
      RESET_TOKEN_LIFETIME = 2.hours
      GENERIC_REQUEST_MESSAGE =
        "If an account exists for that email, password reset instructions have been sent."

      skip_before_action :authenticate_user!
      skip_before_action :require_management_workspace!

      def create
        email = params[:email].to_s.strip.downcase

        ip_allowed = PasswordResetRateLimiter.allowed?(
          scope: "ip",
          value: request.remote_ip,
          limit: 20,
          period: 15.minutes
        )

        email_allowed = if ip_allowed && email.present? && email.length <= 255
          PasswordResetRateLimiter.allowed?(
            scope: "email",
            value: email,
            limit: 5,
            period: 1.hour
          )
        else
          true
        end

        if ip_allowed && email_allowed && email.present? && email.length <= 255
          User.where(email: email).find_each do |user|
            raw_token = SecureRandom.urlsafe_base64(32)

            user.update!(
              password_reset_token_digest: Digest::SHA256.hexdigest(raw_token),
              password_reset_sent_at: Time.current
            )

            begin
              encrypted_token = PasswordResetTokenEncryptor.encrypt(raw_token)
              PasswordResetMailer.reset_instructions(user, encrypted_token).deliver_later
            rescue StandardError => error
              Rails.logger.error(
                "Password reset email delivery failed for user #{user.id}: #{error.class}"
              )
            end
          end
        end

        render json: { message: GENERIC_REQUEST_MESSAGE }, status: :ok
      end

      def update
        raw_token = params[:token].to_s

        if raw_token.blank? || raw_token.length > 256
          return invalid_reset_link
        end

        digest = Digest::SHA256.hexdigest(raw_token)
        user = User.find_by(password_reset_token_digest: digest)

        return invalid_reset_link unless user

        user.with_lock do
          sent_at = user.password_reset_sent_at

          unless user.password_reset_token_digest == digest &&
                 sent_at.present? &&
                 sent_at >= RESET_TOKEN_LIFETIME.ago &&
                 sent_at <= Time.current
            next invalid_reset_link
          end

          password = params[:password].to_s
          confirmation = params[:password_confirmation].to_s

          if password.length < 8
            next render json: {
              errors: ["Password must be at least 8 characters."]
            }, status: :unprocessable_entity
          end

          if password != confirmation
            next render json: {
              errors: ["Password confirmation does not match."]
            }, status: :unprocessable_entity
          end

          if user.update(
            password: password,
            password_confirmation: confirmation,
            password_changed_at: Time.current,
            password_reset_token_digest: nil,
            password_reset_sent_at: nil
          )
            render json: {
              message: "Your password has been reset. You can now sign in."
            }, status: :ok
          else
            render json: {
              errors: user.errors.full_messages
            }, status: :unprocessable_entity
          end
        end
      end

      private

      def invalid_reset_link
        render json: {
          error: "This password reset link is invalid or has expired."
        }, status: :unprocessable_entity
      end
    end
  end
end
