require "timeout"

class DeliverTenantInvitationJob < ApplicationJob
  queue_as :mailers

  discard_on ActiveRecord::RecordNotFound
  retry_on Timeout::Error,
    wait: :polynomially_longer, attempts: 5
  retry_on ResendEmailDelivery::TransientError,
    wait: :polynomially_longer, attempts: 5

  def perform(invitation_id, encrypted_token)
    invitation = TenantInvitation.find(invitation_id)
    return unless invitation.valid_for_activation?

    raw_token = TenantInvitationTokenEncryptor.decrypt(encrypted_token)
    token_digest = Digest::SHA256.hexdigest(raw_token)
    return unless ActiveSupport::SecurityUtils.secure_compare(
      token_digest,
      invitation.token_digest
    )

    TenantInvitationMailer.invitation(invitation, raw_token).deliver_now
  end
end
