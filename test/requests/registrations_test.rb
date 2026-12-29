require "test_helper"

class RegistrationsTest < ActionDispatch::IntegrationTest
  test "registers an organisation but requires email verification before access" do
    assert_enqueued_with(job: DeliverEmailVerificationJob) do
      post "/api/v1/registrations",
        params: registration_params,
        as: :json
    end

    assert_response :created

    body = response.parsed_body
    refute body.key?("token")
    assert_equal "owner@example.com", body.fetch("email")

    organization = Organization.find(body.dig("organization", "id"))
    user = User.find_by!(email: "owner@example.com")
    membership = user.membership_for(organization)
    subscription = organization.organization_subscription

    assert_equal "Example Property Group", organization.name
    assert_nil user.organization_id
    assert_equal "administrator", membership.role
    assert_equal "active", membership.status
    assert_nil user.email_verified_at
    assert user.email_verification_token_digest.present?
    assert user.email_verification_sent_at.present?

    assert_equal "growth", subscription.plan_code
    assert_equal "trialing", subscription.status
    assert_equal 1_500, subscription.price_cents
    assert_equal "USD", subscription.currency
    assert_equal "monthly", subscription.billing_interval
    assert_in_delta 45.days.to_i,
      subscription.trial_ends_at - subscription.trial_started_at, 1

    post "/api/v1/login",
      params: { email: user.email, password: "password123", workspace: "management" },
      as: :json

    assert_response :forbidden
    assert_equal "email_verification_required",
      response.parsed_body.fetch("code")

    organization.parties.create!(
      name: "Registration access check",
      party_type: "individual"
    )

    token = legacy_management_token(user, organization, membership)
    get "/api/v1/parties", headers: bearer_headers(token)

    assert_response :forbidden
    assert_equal "email_verification_required",
      response.parsed_body.fetch("code")
  end

  test "normalises email addresses before creating the account" do
    post "/api/v1/registrations",
      params: registration_params(email: "  OWNER@EXAMPLE.COM  "),
      as: :json

    assert_response :created
    assert_equal "owner@example.com", response.parsed_body.fetch("email")
  end

  test "rejects an email already used by an account in another organisation" do
    existing_organization = Organization.create!(
      name: "Existing organisation #{SecureRandom.hex(4)}"
    )
    existing_user = existing_organization.users.create!(
      email: "owner@example.com",
      first_name: "Existing",
      last_name: "User",
      password: "password123"
    )

    post "/api/v1/registrations",
      params: registration_params,
      as: :json

    assert_response :unprocessable_entity
    assert_match(/already exists/, response.parsed_body.fetch("error"))
    assert_equal existing_organization.id, existing_user.reload.organization_id
    assert_equal 0, Organization.where(name: "Example Property Group").count
  end

  test "rejects an organisation name already in use" do
    Organization.create!(name: "Example Property Group")

    post "/api/v1/registrations",
      params: registration_params,
      as: :json

    assert_response :unprocessable_entity
    assert_equal 1, Organization.where(name: "Example Property Group").count
  end

  test "rejects an enterprise plan" do
    post "/api/v1/registrations",
      params: registration_params(plan_code: "enterprise"),
      as: :json

    assert_response :unprocessable_entity
    assert_equal "Choose a valid subscription plan",
      response.parsed_body.fetch("error")
  end

  test "rejects a password shorter than eight characters" do
    post "/api/v1/registrations",
      params: registration_params(
        password: "short",
        password_confirmation: "short"
      ),
      as: :json

    assert_response :unprocessable_entity
    assert_match(/at least 8 characters/, response.parsed_body.fetch("error"))
  end

  test "rejects passwords longer than bcrypt's supported byte length" do
    password = "a" * 73

    post "/api/v1/registrations",
      params: registration_params(
        password: password,
        password_confirmation: password
      ),
      as: :json

    assert_response :unprocessable_entity
    assert_match(/72 bytes/, response.parsed_body.fetch("error"))
  end

  test "rejects mismatched password confirmation" do
    post "/api/v1/registrations",
      params: registration_params(
        password_confirmation: "different-password"
      ),
      as: :json

    assert_response :unprocessable_entity
    assert_match(/confirmation does not match/, response.parsed_body.fetch("error"))
  end

  test "rejects a missing registration parameter with a bad request response" do
    post "/api/v1/registrations",
      params: {
        organization: { name: "Incomplete organisation" }
      },
      as: :json

    assert_response :bad_request
    assert response.parsed_body.fetch("error").present?
  end

  test "limits registration attempts to five per email per hour" do
    5.times do
      post "/api/v1/registrations",
        params: registration_params(
          plan_code: "invalid",
          organization_name: "Invalid plan organisation #{SecureRandom.hex(4)}"
        ),
        as: :json

      assert_response :unprocessable_entity
    end

    post "/api/v1/registrations",
      params: registration_params(
        plan_code: "invalid",
        organization_name: "Sixth attempt organisation"
      ),
      as: :json

    assert_response :too_many_requests
    assert_match(/Too many registration attempts/, response.parsed_body.fetch("error"))
  end

  test "limits registration attempts to twenty per IP per fifteen minutes" do
    20.times do |index|
      post "/api/v1/registrations",
        params: registration_params(
          email: "attempt-#{index}-#{SecureRandom.hex(4)}@example.com",
          plan_code: "invalid",
          organization_name: "IP attempt organisation #{index} #{SecureRandom.hex(4)}"
        ),
        as: :json

      assert_response :unprocessable_entity
    end

    post "/api/v1/registrations",
      params: registration_params(
        email: "twenty-first-#{SecureRandom.hex(4)}@example.com",
        plan_code: "invalid",
        organization_name: "Twenty-first attempt organisation"
      ),
      as: :json

    assert_response :too_many_requests
  end

  test "creates the account but reports when verification delivery cannot be scheduled" do
    failed_job = Struct.new(:successfully_enqueued?).new(false)

    with_stubbed_method(DeliverEmailVerificationJob, :perform_later, ->(*_args) { failed_job }) do
      post "/api/v1/registrations",
        params: registration_params,
        as: :json
    end

    assert_response :created
    assert_match(/verification email delivery could not be scheduled/,
      response.parsed_body.fetch("message"))

    user = User.find_by!(email: "owner@example.com")
    assert user.email_verification_token_digest.present?
    assert user.email_verification_sent_at.present?
  end

  private

  def registration_params(
    email: "owner@example.com",
    password: "password123",
    password_confirmation: password,
    plan_code: "growth",
    organization_name: "Example Property Group"
  )
    {
      organization: { name: organization_name },
      administrator: {
        first_name: "Alex",
        last_name: "Manager",
        email: email,
        password: password,
        password_confirmation: password_confirmation
      },
      plan_code: plan_code
    }
  end

  def legacy_management_token(user, organization, membership)
    issued_at = Time.current
    expires_at = issued_at + 24.hours
    payload = {
      token_id: SecureRandom.uuid,
      issued_at: issued_at.to_f,
      expires_at: expires_at.to_i,
      user_id: user.id,
      organization_id: organization.id,
      workspace: "management",
      membership_id: membership.id
    }

    Rails.application.message_verifier(:authentication).generate(
      payload,
      purpose: :access_token,
      expires_at: expires_at
    )
  end

  def bearer_headers(token)
    { "Authorization" => "Bearer #{token}" }
  end
end
