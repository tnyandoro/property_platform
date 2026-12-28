require "timeout"

class DeliverVendorTeamInvitationJob < ApplicationJob
  queue_as :mailers
  discard_on ActiveRecord::RecordNotFound
  retry_on Timeout::Error, wait: :polynomially_longer, attempts: 5
  retry_on ResendEmailDelivery::TransientError, wait: :polynomially_longer, attempts: 5

  def perform(invitation_id, encrypted_token)
    invitation = VendorTeamInvitation.find(invitation_id)
    return unless invitation.valid_for_acceptance?

    raw_token = VendorTeamInvitationTokenEncryptor.decrypt(encrypted_token)
    digest = Digest::SHA256.hexdigest(raw_token)
    return unless ActiveSupport::SecurityUtils.secure_compare(digest, invitation.token_digest)

    VendorTeamInvitationMailer.invitation(invitation, raw_token).deliver_now
  end
end
