require "timeout"

class DeliverEmailVerificationJob < ApplicationJob
  queue_as :mailers

  VERIFICATION_TOKEN_LIFETIME = 24.hours

  discard_on ActiveRecord::RecordNotFound

  retry_on Timeout::Error,
    wait: :polynomially_longer,
    attempts: 5

  retry_on ResendEmailDelivery::TransientError,
    wait: :polynomially_longer,
    attempts: 5

  def perform(user_id, encrypted_token)
    user = User.find(user_id)

    return if user.email_verified_at.present?

    sent_at = user.email_verification_sent_at
    digest = user.email_verification_token_digest

    return unless sent_at.present? && digest.present?
    return if sent_at > Time.current
    return if sent_at < VERIFICATION_TOKEN_LIFETIME.ago

    raw_token = EmailVerificationTokenEncryptor.decrypt(encrypted_token)
    supplied_digest = Digest::SHA256.hexdigest(raw_token)

    return unless ActiveSupport::SecurityUtils.secure_compare(
      supplied_digest,
      digest
    )

    EmailVerificationMailer
      .verification_instructions(user, encrypted_token)
      .deliver_now
  end
end
