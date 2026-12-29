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

  def self.call(user:)
    new(user: user).call
  end

  def initialize(user:)
    @user = user
  end

  def call
    raw_token = SecureRandom.urlsafe_base64(32)
    encrypted_token = EmailVerificationTokenEncryptor.encrypt(raw_token)

    @user.with_lock do
      if @user.email_verified_at.present?
        return Result.new(status: :already_verified)
      end

      @user.update!(
        email_verification_token_digest: Digest::SHA256.hexdigest(raw_token),
        email_verification_sent_at: Time.current
      )
    end

    job = DeliverEmailVerificationJob.perform_later(
      @user.id,
      encrypted_token
    )

    if job&.successfully_enqueued?
      Result.new(status: :enqueued)
    else
      Rails.logger.error(
        "Email verification job was not enqueued for user #{@user.id}"
      )
      Result.new(status: :not_enqueued)
    end
  rescue ActiveJob::EnqueueError => error
    Rails.logger.error(
      "Email verification enqueue failed for user #{@user.id}: #{error.class}"
    )
    Result.new(status: :not_enqueued)
  end
end
