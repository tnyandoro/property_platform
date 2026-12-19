class EmailVerificationMailer < ApplicationMailer
  def verification_instructions(user, encrypted_token)
    @user = user
    raw_token = EmailVerificationTokenEncryptor.decrypt(encrypted_token)

    frontend_url = if Rails.env.production?
      ENV.fetch("FRONTEND_URL")
    else
      ENV.fetch("FRONTEND_URL", "http://localhost:5173")
    end.delete_suffix("/")

    @verification_url = "#{frontend_url}/verify-email?token=#{CGI.escape(raw_token)}"

    headers["X-Resend-Idempotency-Key"] =
      "email-verification/#{@user.id}/#{@user.email_verification_token_digest}"

    mail(
      to: @user.email,
      subject: "Verify your PropaKeep email address"
    )
  end
end
