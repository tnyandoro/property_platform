class PasswordResetMailer < ApplicationMailer
  def reset_instructions(user, encrypted_token)
    @user = user
    @organization_name = @user.legacy_organization&.name
    raw_token = PasswordResetTokenEncryptor.decrypt(encrypted_token)

    frontend_url = if Rails.env.production?
      ENV.fetch("FRONTEND_URL")
    else
      ENV.fetch("FRONTEND_URL", "http://localhost:5173")
    end.delete_suffix("/")

    @reset_url = "#{frontend_url}/reset-password?token=#{CGI.escape(raw_token)}"

    mail(
      to: @user.email,
      subject: "Reset your PropaKeep password"
    )
  end
end
