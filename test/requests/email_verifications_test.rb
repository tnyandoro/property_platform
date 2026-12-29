require "test_helper"
require "digest"

class EmailVerificationsTest < ActionDispatch::IntegrationTest
  test "confirms a valid email verification token and permits management login" do
    user, organization = create_unverified_user
    raw_token = "valid-verification-token-#{SecureRandom.hex(8)}"
    set_verification_token(user, raw_token)

    post "/api/v1/email/verification/confirm",
      params: { token: raw_token },
      as: :json

    assert_response :success
    assert user.reload.email_verified_at.present?
    assert_nil user.email_verification_token_digest
    assert_nil user.email_verification_sent_at

    post "/api/v1/login",
      params: { email: user.email, password: "password123", workspace: "management" },
      as: :json

    assert_response :created
    assert response.parsed_body.fetch("token").present?
  end

  test "rejects an expired verification token" do
    user, = create_unverified_user
    raw_token = "expired-verification-token-#{SecureRandom.hex(8)}"
    set_verification_token(user, raw_token, sent_at: 25.hours.ago)

    post "/api/v1/email/verification/confirm",
      params: { token: raw_token },
      as: :json

    assert_response :unprocessable_entity
    assert_nil user.reload.email_verified_at
  end

  test "rejects an invalid verification token" do
    post "/api/v1/email/verification/confirm",
      params: { token: "not-a-valid-token" },
      as: :json

    assert_response :unprocessable_entity
  end

  test "a verification token can only be used once" do
    user, = create_unverified_user
    raw_token = "single-use-token-#{SecureRandom.hex(8)}"
    set_verification_token(user, raw_token)

    2.times do |attempt|
      post "/api/v1/email/verification/confirm",
        params: { token: raw_token },
        as: :json

      if attempt.zero?
        assert_response :success
      else
        assert_response :unprocessable_entity
      end
    end
  end

  test "resend responds generically when the email is unknown" do
    post "/api/v1/email/verification/resend",
      params: { email: "unknown-#{SecureRandom.hex(5)}@example.com" },
      as: :json

    assert_response :success
    assert_match(/If an unverified account exists/, response.parsed_body.fetch("message"))
  end

  test "resend rotates the token and enqueues a delivery job" do
    user, = create_unverified_user
    old_digest = user.email_verification_token_digest

    assert_enqueued_with(job: DeliverEmailVerificationJob) do
      post "/api/v1/email/verification/resend",
        params: { email: user.email },
        as: :json
    end

    assert_response :success
    user.reload
    assert_not_equal old_digest, user.email_verification_token_digest
    assert user.email_verification_sent_at.present?
  end

  test "resend keeps a generic response when the delivery job cannot be enqueued" do
    user, = create_unverified_user
    old_digest = user.email_verification_token_digest
    failed_job = Struct.new(:successfully_enqueued?).new(false)

    with_stubbed_method(DeliverEmailVerificationJob, :perform_later, ->(*_args) { failed_job }) do
      post "/api/v1/email/verification/resend",
        params: { email: user.email },
        as: :json
    end

    assert_response :success
    assert_match(/If an unverified account exists/, response.parsed_body.fetch("message"))
    assert_not_equal old_digest, user.reload.email_verification_token_digest
  end

  private

  def create_unverified_user
    result = OrganizationRegistration.call(
      organization_name: "Verification Org #{SecureRandom.hex(4)}",
      first_name: "Alex",
      last_name: "Manager",
      email: "verify-#{SecureRandom.hex(5)}@example.com",
      password: "password123",
      password_confirmation: "password123",
      plan_code: "growth"
    )

    [result.user, result.organization]
  end

  def set_verification_token(user, raw_token, sent_at: Time.current)
    user.update!(
      email_verification_token_digest: Digest::SHA256.hexdigest(raw_token),
      email_verification_sent_at: sent_at
    )
  end
end
