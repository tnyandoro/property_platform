require "test_helper"

class EmailVerificationDeliveryTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(
      email: "verification-#{SecureRandom.hex(5)}@example.com",
      first_name: "Test",
      last_name: "User",
      password: "password123"
    )
  end

  test "persists a token and enqueues the verification job" do
    result = nil

    assert_enqueued_with(job: DeliverEmailVerificationJob) do
      result = EmailVerificationDelivery.call(user: @user)
    end

    assert result.enqueued?
    @user.reload
    assert @user.email_verification_token_digest.present?
    assert @user.email_verification_sent_at.present?
  end

  test "retains the token and reports an enqueue failure" do
    failed_job = Struct.new(:successfully_enqueued?).new(false)

    with_stubbed_method(DeliverEmailVerificationJob, :perform_later, ->(*_args) { failed_job }) do
      result = EmailVerificationDelivery.call(user: @user)

      refute result.enqueued?
      assert_equal :not_enqueued, result.status
    end

    @user.reload
    assert @user.email_verification_token_digest.present?
    assert @user.email_verification_sent_at.present?
  end

  test "does not enqueue another verification for an already verified user" do
    @user.update!(email_verified_at: Time.current)

    assert_no_enqueued_jobs only: DeliverEmailVerificationJob do
      result = EmailVerificationDelivery.call(user: @user)
      assert result.already_verified?
    end
  end
end
