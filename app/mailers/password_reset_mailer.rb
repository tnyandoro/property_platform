class PasswordResetMailer < ApplicationMailer
  def reset_instructions(user, raw_token)
    @user = user

    frontend_url = ENV.fetch(
      "FRONTEND_URL",
      "http://localhost:5173"
    ).delete_suffix("/")

    @reset_url = "#{frontend_url}/reset-password?token=#{CGI.escape(raw_token)}"

    mail(
      to: @user.email,
      subject: "Reset your PropaKeep password"
    )
  end
end