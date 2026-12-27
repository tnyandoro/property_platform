class ExpireVendorTeamInvitationsJob < ApplicationJob
  queue_as :maintenance

  def perform(now = Time.current)
    VendorTeamInvitation.where(status: "pending").where("expires_at <= ?", now).find_each do |invitation|
      invitation.with_lock do
        next unless invitation.status == "pending" && invitation.expires_at <= now

        invitation.update!(status: "expired", expired_at: now)
        VendorTeamActivityEvent.record!(
          vendor_business: invitation.vendor_business,
          actor: nil,
          event_type: "invitation_expired",
          subject: invitation,
          metadata: {
            email: invitation.email,
            role: invitation.role,
            expires_at: invitation.expires_at.iso8601
          }
        )
      end
    end
  end
end
