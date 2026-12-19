require "test_helper"

class LinkwaVerificationControllerTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(
      name: "Linkwa verification organisation #{SecureRandom.hex(4)}"
    )

    @administrator = @organization.users.create!(
      email: "verify-admin-#{SecureRandom.hex(4)}@example.com",
      first_name: "Verify",
      last_name: "Admin",
      password: "password123",
      organization_role: "administrator"
    )

    @member = @organization.users.create!(
      email: "verify-member-#{SecureRandom.hex(4)}@example.com",
      first_name: "Verify",
      last_name: "Member",
      password: "password123",
      organization_role: "member"
    )

    @subscription = @organization.create_organization_subscription!(
      plan_code: "growth",
      status: "trialing",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 1_500,
      trial_started_at: 1.day.ago,
      trial_ends_at: 44.days.from_now
    )

    @checkout = @subscription.linkwa_checkouts.create!(
      plan_code: "professional",
      billing_interval: "annual",
      amount_cents: 35_000,
      currency: "USD",
      status: "pending",
      external_payment_link_id: "external-link-123",
      checkout_url: "https://sandbox.linkwa.co.zw/pay/test-123"
    )

    @admin_token = login_as(@administrator)
    @member_token = login_as(@member)
  end

  test "verifies a paid payment and activates the purchased subscription" do
    with_linkwa_client(status_response) do
      post_verification
    end

    assert_response :success
    assert_equal "verified", response.parsed_body.fetch("status")

    assert_equal "paid", @checkout.reload.status
    assert_equal "professional", @subscription.reload.plan_code
    assert_equal "active", @subscription.status
    assert_equal "annual", @subscription.billing_interval
    assert_equal 35_000, @subscription.price_cents
    assert_equal "PAY-VERIFY-123", @subscription.provider_subscription_reference
    assert_equal 1, @checkout.linkwa_payments.count
    assert_equal "paid", @checkout.linkwa_payments.first.status
  end

  test "records a late confirmed payment for manual review without activating the subscription" do
    @checkout.update!(expires_at: 1.minute.ago)

    with_linkwa_client(status_response) do
      post_verification
    end

    assert_response :success
    assert_equal "manual_review", response.parsed_body.fetch("status")
    assert_equal "expired", @checkout.reload.status
    assert_equal "growth", @subscription.reload.plan_code
    assert_equal "trialing", @subscription.status

    payment = @checkout.linkwa_payments.sole
    assert_equal "review", payment.status
    assert_equal "PAY-VERIFY-123", payment.payment_reference
  end

  test "leaves the subscription unchanged while Linkwa reports a pending payment" do
    response_body = status_response.merge("status" => "PENDING")

    with_linkwa_client(response_body) do
      post_verification
    end

    assert_response :success
    assert_equal "pending", response.parsed_body.fetch("status")
    assert_equal "pending", @checkout.reload.status
    assert_equal "growth", @subscription.reload.plan_code
    assert_equal "trialing", @subscription.status
    assert_equal 0, @checkout.linkwa_payments.count
  end

  test "rejects a short URL that does not belong to the checkout" do
    with_linkwa_client(status_response) do
      post_verification(short_url: "another-checkout")
    end

    assert_response :unprocessable_entity
    assert_equal "pending", @checkout.reload.status
    assert_equal "trialing", @subscription.reload.status
    assert_equal 0, @checkout.linkwa_payments.count
  end

  test "rejects a provider response with a mismatched payment reference" do
    response_body = status_response.merge(
      "payment_reference" => "SOMEONE-ELSES-PAYMENT"
    )

    with_linkwa_client(response_body) do
      post_verification
    end

    assert_response :unprocessable_entity
    assert_equal "pending", @checkout.reload.status
    assert_equal "trialing", @subscription.reload.status
    assert_equal 0, @checkout.linkwa_payments.count
  end

  test "records a provider-confirmed payment with the wrong amount for manual review" do
    response_body = status_response.merge("amount" => "20.00")

    with_linkwa_client(response_body) do
      post_verification
    end

    assert_response :success
    assert_equal "manual_review", response.parsed_body.fetch("status")
    assert_equal "review", @checkout.reload.status
    assert_equal "growth", @subscription.reload.plan_code
    assert_equal "trialing", @subscription.status
    assert_equal "review", @checkout.linkwa_payments.first.status
  end

  test "returns verified for an exact duplicate paid payment" do
    @checkout.linkwa_payments.create!(
      organization_subscription: @subscription,
      payment_reference: "PAY-VERIFY-123",
      external_payment_link_id: "external-link-123",
      amount_cents: 35_000,
      currency: "USD",
      status: "paid",
      paid_at: Time.iso8601("2026-12-15T10:00:00Z"),
      payload: status_response
    )

    with_linkwa_client(status_response) do
      post_verification
    end

    assert_response :success
    assert_equal "verified", response.parsed_body.fetch("status")
    assert_equal "trialing", @subscription.reload.status
  end

  test "returns a gateway error when Linkwa cannot be reached" do
    client = Object.new
    client.define_singleton_method(:payment_status) do |**_arguments|
      raise Linkwa::Client::Error, "Provider unavailable"
    end

    with_linkwa_client(client) do
      post_verification
    end

    assert_response :bad_gateway
    assert_equal "pending", @checkout.reload.status
    assert_equal "trialing", @subscription.reload.status
  end

  test "rejects verification by a non-administrator" do
    post_verification(token: @member_token)

    assert_response :forbidden
    assert_equal "pending", @checkout.reload.status
    assert_equal 0, @checkout.linkwa_payments.count
  end

  private

  def login_as(user)
    user.update!(email_verified_at: Time.current) if user.email_verified_at.nil?
    post "/api/v1/login", params: {
      email: user.email,
      password: "password123",
      workspace: "management",
      organization_id: @organization.id
    }, as: :json

    assert_response :created
    response.parsed_body.fetch("token")
  end

  def post_verification(token: @admin_token, short_url: "test-123")
    post "/api/v1/subscription/linkwa_verify",
      params: {
        checkout_id: @checkout.id,
        short_url: short_url,
        payment_reference: "PAY-VERIFY-123"
      },
      headers: { "Authorization" => "Bearer #{token}" },
      as: :json
  end

  def with_linkwa_client(client_or_response)
    client = if client_or_response.is_a?(Hash)
      response = client_or_response
      Object.new.tap do |stub|
        stub.define_singleton_method(:payment_status) do |**_arguments|
          response
        end
      end
    else
      client_or_response
    end

    original_new = Linkwa::Client.method(:new)
    Linkwa::Client.singleton_class.define_method(:new) { client }
    yield
  ensure
    Linkwa::Client.singleton_class.define_method(:new, original_new) if original_new
  end

  def status_response
    {
      "payment_reference" => "PAY-VERIFY-123",
      "currency_code" => "USD",
      "status" => "PAID",
      "short_url" => "test-123",
      "amount" => "350.00",
      "payment_date_time" => "2026-12-15T10:00:00Z"
    }
  end
end
