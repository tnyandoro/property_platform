require "test_helper"

class LinkwaWebhooksControllerTest < ActionDispatch::IntegrationTest
  SECRET = "test-linkwa-webhook-secret"

  setup do
    @previous_secret = ENV["LINKWA_WEBHOOK_SECRET"]
    ENV["LINKWA_WEBHOOK_SECRET"] = SECRET

    organization = Organization.create!(name: "Linkwa webhook organisation")
    @subscription = organization.create_organization_subscription!(
      plan_code: "growth",
      status: "trialing",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 1_500,
      trial_started_at: 1.day.ago,
      trial_ends_at: 44.days.from_now,
      payment_provider: "linkwa",
      provider_payment_link_id: "linkwa-link-123"
    )
  end

  teardown do
    ENV["LINKWA_WEBHOOK_SECRET"] = @previous_secret
  end

  test "rejects a missing or invalid signature" do
    post "/api/v1/webhooks/linkwa",
      params: JSON.generate(event_payload),
      headers: { "CONTENT_TYPE" => "application/json" }

    assert_response :unauthorized
    assert_not_equal "active", @subscription.reload.status
  end

  test "activates a subscription only for a correctly signed matching payment" do
    deliver(event_payload)

    assert_response :ok
    assert_equal "active", @subscription.reload.status
    assert_equal "PAY-123456789", @subscription.provider_subscription_reference
    assert_equal 1, @subscription.linkwa_payments.where(status: "paid").count
    assert_operator @subscription.current_period_ends_at, :>, Time.current
    assert_nil @subscription.trial_started_at
    assert_nil @subscription.trial_ends_at
  end

  test "duplicate delivery is idempotent" do
    deliver(event_payload)
    first_period_end = @subscription.reload.current_period_ends_at

    deliver(event_payload)

    assert_response :ok
    assert_equal 1, @subscription.linkwa_payments.where(status: "paid").count
    assert_equal first_period_end, @subscription.reload.current_period_ends_at
  end

  test "does not activate a subscription when the amount does not match" do
    deliver(event_payload.merge("amount" => 12.00))

    assert_response :service_unavailable
    assert_equal "trialing", @subscription.reload.status
    assert_empty @subscription.linkwa_payments
  end

  test "does not activate a subscription for an unknown payment link" do
    deliver(event_payload.merge("external_payment_link_id" => "unknown-link"))

    assert_response :service_unavailable
    assert_equal "trialing", @subscription.reload.status
  end

  test "acknowledges unrelated signed events without changing subscriptions" do
    deliver(event_payload.merge("event" => "payout.completed"))

    assert_response :ok
    assert_equal "trialing", @subscription.reload.status
    assert_empty @subscription.linkwa_payments
  end

  private

  def event_payload
    {
      "event" => "payment.completed",
      "payment_link_name" => "PropaKeep Growth Monthly",
      "status" => "PAID",
      "reference" => "PAY-123456789",
      "receipt_id" => "REC-987654321",
      "amount" => 15.00,
      "currency" => "USD",
      "external_payment_link_id" => "linkwa-link-123",
      "checkout_url" => "https://linkwa.com/pay/test123",
      "payment_date_time" => "2026-12-11T10:00:00Z",
      "customer" => {
        "name" => "Test Customer",
        "email" => "customer@example.com",
        "phone" => "263771234567"
      }
    }
  end

  def deliver(payload)
    raw_body = JSON.generate(payload)
    signature = OpenSSL::HMAC.hexdigest("SHA256", SECRET, raw_body)

    post "/api/v1/webhooks/linkwa",
      params: raw_body,
      headers: {
        "CONTENT_TYPE" => "application/json",
        "X-Linkwa-Signature" => signature
      }
  end
end
