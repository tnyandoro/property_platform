class VendorTeamInvitationMailer < ApplicationMailer
  def invitation(invitation, raw_token)
    @invitation = invitation
    frontend_url = ENV.fetch("FRONTEND_URL", "http://localhost:5173").delete_suffix("/")
    @acceptance_url = "#{frontend_url}/vendor/accept-invitation?token=#{CGI.escape(raw_token)}"
    headers["X-Resend-Idempotency-Key"] = "vendor-team-invitation/#{invitation.id}/#{invitation.token_digest}"
    mail(to: invitation.email, subject: "You're invited to join #{invitation.vendor_business.business_name} on PropaKeep")
  end
end
