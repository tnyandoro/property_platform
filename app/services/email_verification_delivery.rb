require "digest"

class EmailVerificationDelivery
  Result = Struct.new(:status, keyword_init: true) do
    def enqueued?
      status == :enqueued
    end

    def already_verified?
      status == :already_verified
    end
  end

  Prepared = Struct.new(:digest, :encrypted_token, :sent_at, keyword_init: true)

  def self.prepare
    raw_token = SecureRandom.urlsafe_base64(32)

    Prepared.new(
      digest: Digest::SHA256.hexdigest(raw_token),
      encrypted_token: EmailVerificationTokenEncryptor.encrypt(raw_token),
      sent_at: Time.current
    )
  end

  def self.enqueue(user:, encrypted_token:)
    job = DeliverEmailVerificationJob.perform_later(user.id, encrypted_token)

    if job&.successfully_enqueued?
      Result.new(status: :enqueued)
    else
      Rails.logger.error(
        "Email verification job was not enqueued for user #{user.id}"
      )
      Result.new(status: :not_enqueued)
    end
  rescue ActiveJob::EnqueueError => error
    Rails.logger.error(
      "Email verification enqueue failed for user #{user.id}: #{error.class}"
    )
    Result.new(status: :not_enqueued)
  end

  def self.call(user:)
    prepared = prepare

    user.with_lock do
      return Result.new(status: :already_verified) if user.email_verified_at.present?

      user.update!(
        email_verification_token_digest: prepared.digest,
        email_verification_sent_at: prepared.sent_at
      )
    end

    enqueue(user: user, encrypted_token: prepared.encrypted_token)
  end
end
