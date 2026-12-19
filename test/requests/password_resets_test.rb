require "test_helper"

class PasswordResetsTest < ActionDispatch::IntegrationTest
  setup do
    ActionMailer::Base.deliveries.clear

    @organization = Organization.create!(name: "Password reset #{SecureRandom.hex(4)}")
    @user = create_user(@organization, "reset-user")
  end

  test "oversized email receives the generic response without sending mail" do
    post "/api/v1/password/forgot",
      params: { email: "#{'a' * 256}@example.com" },
      as: :json

    assert_response :ok
    assert_equal(
      "If an account exists for that email, password reset instructions have been sent.",
      response.parsed_body.fetch("message")
    )
    assert_empty ActionMailer::Base.deliveries
  end

  test "unknown email receives the same generic response without sending mail" do
    post "/api/v1/password/forgot",
      params: { email: "unknown-#{SecureRandom.hex(4)}@example.com" },
      as: :json

    assert_response :ok
    assert_equal(
      "If an account exists for that email, password reset instructions have been sent.",
      response.parsed_body.fetch("message")
    )
    assert_empty ActionMailer::Base.deliveries
  end

  test "email enqueue failure is logged without exposing it in the response" do
    original_mailer_method = PasswordResetMailer.method(:reset_instructions)
    original_logger = Rails.logger
    log_output = StringIO.new
    Rails.logger = Logger.new(log_output)

    PasswordResetMailer.define_singleton_method(:reset_instructions) do |*|
      delivery = Object.new
      delivery.define_singleton_method(:deliver_later) do
        raise StandardError, "mail provider details"
      end
      delivery
    end

    post "/api/v1/password/forgot",
      params: { email: @user.email },
      as: :json

    assert_response :ok
    assert_equal(
      "If an account exists for that email, password reset instructions have been sent.",
      response.parsed_body.fetch("message")
    )
    assert @user.reload.password_reset_token_digest.present?

    log_message = log_output.string
    assert_includes log_message, "Password reset email delivery failed"
    assert_includes log_message, @user.id.to_s
    assert_includes log_message, "StandardError"
    assert_not_includes log_message, "mail provider details"
  ensure
    PasswordResetMailer.define_singleton_method(
      :reset_instructions,
      original_mailer_method
    ) if original_mailer_method
    Rails.logger = original_logger if original_logger
  end

  test "requesting a reset stores only a digest and emails the decrypted token" do
    perform_enqueued_jobs do
      post "/api/v1/password/forgot",
        params: { email: @user.email.upcase },
        as: :json
    end

    assert_response :ok
    assert_equal 1, ActionMailer::Base.deliveries.length

    mail = ActionMailer::Base.deliveries.last
    assert_equal [@user.email], mail.to
    assert_includes mail.body.decoded, "Organisation: #{@organization.name}"
    token = extract_token(mail)
    assert token.present?

    encrypted_token = PasswordResetTokenEncryptor.encrypt(token)
    assert_not_equal token, encrypted_token
    assert_equal token, PasswordResetTokenEncryptor.decrypt(encrypted_token)

    @user.reload
    assert_equal Digest::SHA256.hexdigest(token), @user.password_reset_token_digest
    assert_not_equal token, @user.password_reset_token_digest
    assert @user.password_reset_sent_at.present?
  end

  test "reset changes the password once and invalidates existing access tokens" do
    post "/api/v1/login",
      params: {
        email: @user.email,
        password: "OldPassword123!",
        organization_id: @organization.id,
        workspace: "management"
      },
      as: :json

    assert_response :created
    old_access_token = response.parsed_body.fetch("token")

    token = request_reset
    post "/api/v1/password/reset",
      params: reset_params(token, "NewPassword123!"),
      as: :json

    assert_response :ok
    @user.reload
    assert @user.authenticate("NewPassword123!")
    assert_nil @user.password_reset_token_digest
    assert_nil @user.password_reset_sent_at
    assert @user.password_changed_at.present?

    get "/api/v1/parties",
      headers: { "Authorization" => "Bearer #{old_access_token}" }
    assert_response :unauthorized

    post "/api/v1/login",
      params: {
        email: @user.email,
        password: "OldPassword123!",
        organization_id: @organization.id,
        workspace: "management"
      },
      as: :json
    assert_response :unauthorized

    post "/api/v1/password/reset",
      params: reset_params(token, "AnotherPassword123!"),
      as: :json
    assert_response :unprocessable_entity

    post "/api/v1/login",
      params: {
        email: @user.email,
        password: "NewPassword123!",
        organization_id: @organization.id,
        workspace: "management"
      },
      as: :json
    assert_response :created
  end

  test "blank reset token is rejected" do
    post "/api/v1/password/reset",
      params: reset_params("", "NewPassword123!"),
      as: :json

    assert_response :unprocessable_entity
    assert_match(/invalid or has expired/, response.parsed_body.fetch("error"))
  end

  test "oversized reset token is rejected" do
    post "/api/v1/password/reset",
      params: reset_params("a" * 257, "NewPassword123!"),
      as: :json

    assert_response :unprocessable_entity
    assert_match(/invalid or has expired/, response.parsed_body.fetch("error"))
  end

  test "expired reset links are rejected" do
    token = request_reset
    @user.update!(password_reset_sent_at: 3.hours.ago)

    post "/api/v1/password/reset",
      params: reset_params(token, "NewPassword123!"),
      as: :json

    assert_response :unprocessable_entity
    assert_match(/invalid or has expired/, response.parsed_body.fetch("error"))
    assert @user.reload.password_reset_token_digest.present?
  end

  test "reset reports account validation errors without consuming the token" do
    token = request_reset
    digest = Digest::SHA256.hexdigest(token)
    user = @user
    original_find_by = User.method(:find_by)
    original_update = user.method(:update)

    User.define_singleton_method(:find_by) do |*args, **kwargs|
      if kwargs[:password_reset_token_digest] == digest
        user
      else
        original_find_by.call(*args, **kwargs)
      end
    end

    user.define_singleton_method(:update) do |*|
      errors.add(:first_name, :blank)
      false
    end

    post "/api/v1/password/reset",
      params: reset_params(token, "NewPassword123!"),
      as: :json

    assert_response :unprocessable_entity
    assert_includes response.parsed_body.fetch("errors"), "First name can't be blank"
    assert_equal digest, user.reload.password_reset_token_digest
  ensure
    User.define_singleton_method(:find_by, original_find_by) if original_find_by
    user.define_singleton_method(:update, original_update) if original_update
  end

  test "short passwords and mismatched confirmations do not consume the token" do
    token = request_reset

    post "/api/v1/password/reset",
      params: reset_params(token, "short"),
      as: :json
    assert_response :unprocessable_entity

    post "/api/v1/password/reset",
      params: reset_params(token, "NewPassword123!", "DifferentPassword123!"),
      as: :json
    assert_response :unprocessable_entity

    assert @user.reload.password_reset_token_digest.present?
  end

  test "same email in different organizations receives a reset email for each account" do
    shared_email = "shared-#{SecureRandom.hex(4)}@example.com"
    @user.update!(email: shared_email)

    other_organization = Organization.create!(name: "Other reset org #{SecureRandom.hex(4)}")
    other_user = create_user(other_organization, "other-reset-user", email: shared_email)

    perform_enqueued_jobs do
      post "/api/v1/password/forgot",
        params: { email: shared_email },
        as: :json
    end

    assert_response :ok
    assert_equal 2, ActionMailer::Base.deliveries.length
    assert_equal [shared_email], ActionMailer::Base.deliveries.first.to
    assert_equal [shared_email], ActionMailer::Base.deliveries.second.to
    assert @user.reload.password_reset_token_digest.present?
    assert other_user.reload.password_reset_token_digest.present?
  end

  test "email rate limit allows five requests per hour" do
    perform_enqueued_jobs do
      6.times do
        post "/api/v1/password/forgot",
          params: { email: @user.email },
          as: :json

        assert_response :ok
      end
    end

    assert_equal 5, ActionMailer::Base.deliveries.length
    assert @user.reload.password_reset_token_digest.present?
  end

  test "IP rate limit allows twenty requests per fifteen minutes" do
    perform_enqueued_jobs do
      20.times do
        post "/api/v1/password/forgot",
          params: { email: "unknown-#{SecureRandom.hex(8)}@example.com" },
          as: :json

        assert_response :ok
      end

      post "/api/v1/password/forgot",
        params: { email: @user.email },
        as: :json
    end

    assert_response :ok
    assert_equal(
      "If an account exists for that email, password reset instructions have been sent.",
      response.parsed_body.fetch("message")
    )
    assert_empty ActionMailer::Base.deliveries
    assert_nil @user.reload.password_reset_token_digest
  end

  test "legacy 24-hour access tokens are invalidated after a password change" do
    membership = @user.membership_for(@organization)
    expires_at = 24.hours.from_now
    token = Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        expires_at: expires_at.to_i,
        user_id: @user.id,
        organization_id: @organization.id,
        membership_id: membership.id,
        workspace: "management"
      },
      purpose: :access_token,
      expires_at: expires_at
    )

    @user.update!(password_changed_at: Time.current)

    get "/api/v1/parties",
      headers: { "Authorization" => "Bearer #{token}" }

    assert_response :unauthorized
  end

  private

  def create_user(organization, prefix, email: nil)
    organization.users.create!(
      email: email || "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: "Test",
      last_name: "User",
      password: "OldPassword123!",
      organization_role: "administrator",
      email_verified_at: Time.current
    )
  end

  def request_reset
    perform_enqueued_jobs do
      post "/api/v1/password/forgot",
        params: { email: @user.email },
        as: :json
    end

    assert_response :ok
    extract_token(ActionMailer::Base.deliveries.last)
  end

  def extract_token(mail)
    mail.body.decoded[/reset-password\?token=([A-Za-z0-9_-]+)/, 1]
  end

  def reset_params(token, password, confirmation = password)
    {
      token: token,
      password: password,
      password_confirmation: confirmation
    }
  end
end
