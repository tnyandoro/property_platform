class TenantNotificationMailer < ApplicationMailer
  def notification
    @notification = params.fetch(:notification)
    @tenant = @notification.tenant_profile.user
    frontend_url = ENV.fetch("FRONTEND_URL", "http://localhost:5173").delete_suffix("/")

    headers["X-Resend-Idempotency-Key"] = "tenant-notification/#{@notification.id}"

    body = [
      "Hello #{@tenant.first_name},",
      "",
      @notification.title,
      "",
      @notification.body,
      "",
      "View your tenancy and updates in PropaKeep:",
      frontend_url,
      "",
      "This is an automated notification from PropaKeep."
    ].join("\n")

    mail(
      to: @tenant.email,
      subject: "PropaKeep: #{@notification.title}",
      body: body
    )
  end
end
