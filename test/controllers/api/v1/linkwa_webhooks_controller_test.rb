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

  test "activates a subscription only for a correctly signed matching legacy payment" do
    deliver(event_payload)

    assert_response :ok
    assert_equal "active", @subscription.reload.status
    assert_equal "PAY-123456789", @subscription.provider_subscription_reference
    assert_equal 1, @subscription.linkwa_payments.where(status: "paid").count
    assert_operator @subscription.current_period_ends_at, :>, Time.current
    assert_nil @subscription.trial_started_at
    assert_nil @subscription.trial_ends_at
  end

  test "duplicate legacy delivery is idempotent" do
    deliver(event_payload)
    first_period_end = @subscription.reload.current_period_ends_at

    deliver(event_payload)

    assert_response :ok
    assert_equal 1, @subscription.linkwa_payments.where(status: "paid").count
    assert_equal first_period_end, @subscription.reload.current_period_ends_at
  end

  test "records a mismatched legacy payment for review without activating" do
    deliver(event_payload.merge("amount" => 12.00))

    assert_response :ok
    assert_equal "trialing", @subscription.reload.status

    payment = @subscription.linkwa_payments.find_by!(payment_reference: "PAY-123456789")
    assert_equal "review", payment.status
    assert_nil @subscription.current_period_starts_at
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

  test "activates the purchased plan after a matching checkout payment" do
    checkout = create_checkout

    deliver(
      event_payload.merge(
        "reference" => "CHECKOUT-PAY-001",
        "external_payment_link_id" => checkout.external_payment_link_id,
        "amount" => 350.00
      )
    )

    assert_response :ok

    checkout.reload
    subscription = @subscription.reload
    payment = checkout.linkwa_payments.find_by!(payment_reference: "CHECKOUT-PAY-001")

    assert_equal "paid", checkout.status
    assert_equal "paid", payment.status
    assert_equal checkout.id, payment.linkwa_checkout_id
    assert_equal "professional", subscription.plan_code
    assert_equal "annual", subscription.billing_interval
    assert_equal 35_000, subscription.price_cents
    assert_equal "USD", subscription.currency
    assert_equal "active", subscription.status
    assert_equal "CHECKOUT-PAY-001", subscription.provider_subscription_reference
    assert_nil subscription.trial_started_at
    assert_nil subscription.trial_ends_at
    assert_equal payment.paid_at, subscription.current_period_starts_at
  end

  test "records a late checkout payment for review without activating the subscription" do
    checkout = create_checkout
    checkout.update!(expires_at: 1.minute.ago)

    deliver(
      event_payload.merge(
        "reference" => "CHECKOUT-LATE-001",
        "external_payment_link_id" => checkout.external_payment_link_id,
        "amount" => 350.00
      )
    )

    assert_response :ok
    assert_equal "expired", checkout.reload.status
    assert_equal "trialing", @subscription.reload.status
    assert_equal "growth", @subscription.plan_code

    payment = checkout.linkwa_payments.find_by!(
      payment_reference: "CHECKOUT-LATE-001"
    )
    assert_equal "review", payment.status
  end

  test "duplicate checkout delivery does not create another payment or extend the period" do
    checkout = create_checkout
    payload = event_payload.merge(
      "reference" => "CHECKOUT-PAY-002",
      "external_payment_link_id" => checkout.external_payment_link_id,
      "amount" => 350.00
    )

    deliver(payload)
    first_period_end = @subscription.reload.current_period_ends_at

    deliver(payload)

    assert_response :ok
    assert_equal "paid", checkout.reload.status
    assert_equal 1, checkout.linkwa_payments.count
    assert_equal first_period_end, @subscription.reload.current_period_ends_at
  end

  test "rejects a checkout webhook missing its external payment link ID" do
    checkout = create_checkout
    payload = event_payload.merge(
      "reference" => "CHECKOUT-PAY-MISSING-ID",
      "amount" => 350.00
    ).except("external_payment_link_id")

    deliver(payload)

    assert_response :unprocessable_entity
    assert_equal "pending", checkout.reload.status
    assert_equal "trialing", @subscription.reload.status
    assert_empty checkout.linkwa_payments
  end

  test "records a checkout amount mismatch for review without activating the subscription" do
    checkout = create_checkout

    deliver(
      event_payload.merge(
        "reference" => "CHECKOUT-PAY-003",
        "external_payment_link_id" => checkout.external_payment_link_id,
        "amount" => 300.00
      )
    )

    assert_response :ok
    assert_equal "review", checkout.reload.status
    assert_equal "trialing", @subscription.reload.status
    assert_equal "review", checkout.linkwa_payments.find_by!(
      payment_reference: "CHECKOUT-PAY-003"
    ).status
  end

  test "records a checkout currency mismatch for review without activating the subscription" do
    checkout = create_checkout

    deliver(
      event_payload.merge(
        "reference" => "CHECKOUT-PAY-004",
        "external_payment_link_id" => checkout.external_payment_link_id,
        "amount" => 350.00,
        "currency" => "ZAR"
      )
    )

    assert_response :ok
    assert_equal "review", checkout.reload.status
    assert_equal "trialing", @subscription.reload.status
    assert_equal "review", checkout.linkwa_payments.find_by!(
      payment_reference: "CHECKOUT-PAY-004"
    ).status
  end

  test "a second payment reference on an already paid checkout is flagged for review" do
    checkout = create_checkout
    first_payload = event_payload.merge(
      "reference" => "CHECKOUT-PAY-005",
      "external_payment_link_id" => checkout.external_payment_link_id,
      "amount" => 350.00
    )

    deliver(first_payload)
    first_period_end = @subscription.reload.current_period_ends_at

    deliver(
      first_payload.merge(
        "reference" => "CHECKOUT-PAY-006"
      )
    )

    assert_response :ok
    assert_equal "paid", checkout.reload.status
    assert_equal 2, checkout.linkwa_payments.count
    assert_equal "review", checkout.linkwa_payments.find_by!(
      payment_reference: "CHECKOUT-PAY-006"
    ).status
    assert_equal first_period_end, @subscription.reload.current_period_ends_at
  end


  test "does not reuse a legacy payment reference for a checkout payment" do
    deliver(event_payload)

    checkout = create_checkout
    deliver(
      event_payload.merge(
        "external_payment_link_id" => checkout.external_payment_link_id,
        "amount" => 350.00
      )
    )

    assert_response :ok
    assert_equal "active", @subscription.reload.status
    assert_equal "growth", @subscription.plan_code
    assert_equal "pending", checkout.reload.status
    assert_equal 1, LinkwaPayment.where(payment_reference: "PAY-123456789").count

    payment = LinkwaPayment.find_by!(payment_reference: "PAY-123456789")
    assert_nil payment.linkwa_checkout_id
    assert_equal "paid", payment.status
  end

  test "does not reuse a checkout payment reference for another legacy subscription" do
    checkout = create_checkout
    reference = "CROSS-FLOW-PAY-001"

    deliver(
      event_payload.merge(
        "reference" => reference,
        "external_payment_link_id" => checkout.external_payment_link_id,
        "amount" => 350.00
      )
    )

    other_organization = Organization.create!(
      name: "Other Linkwa organisation #{SecureRandom.hex(4)}"
    )
    other_subscription = other_organization.create_organization_subscription!(
      plan_code: "growth",
      status: "trialing",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 1_500,
      trial_started_at: 1.day.ago,
      trial_ends_at: 44.days.from_now,
      payment_provider: "linkwa",
      provider_payment_link_id: "other-legacy-link-#{SecureRandom.hex(4)}"
    )

    deliver(
      event_payload.merge(
        "reference" => reference,
        "external_payment_link_id" => other_subscription.provider_payment_link_id
      )
    )

    assert_response :ok
    assert_equal "paid", checkout.reload.status
    assert_equal "active", @subscription.reload.status
    assert_equal "trialing", other_subscription.reload.status
    assert_empty other_subscription.linkwa_payments

    payment = LinkwaPayment.find_by!(payment_reference: reference)
    assert_equal checkout.id, payment.linkwa_checkout_id
    assert_equal "paid", payment.status
    assert_equal 1, LinkwaPayment.where(payment_reference: reference).count
  end


  test "rejects malformed JSON with a bad request response" do
    raw_body = "{invalid-json"
    signature = OpenSSL::HMAC.hexdigest("SHA256", SECRET, raw_body)

    post "/api/v1/webhooks/linkwa",
      params: raw_body,
      headers: {
        "CONTENT_TYPE" => "application/json",
        "X-Linkwa-Signature" => signature
      }

    assert_response :bad_request
    assert_equal "trialing", @subscription.reload.status
    assert_empty @subscription.linkwa_payments
  end

  test "rejects an invalid payment timestamp" do
    deliver(event_payload.merge("payment_date_time" => "not-a-timestamp"))

    assert_response :unprocessable_entity
    assert_equal "trialing", @subscription.reload.status
    assert_empty @subscription.linkwa_payments
  end


  private

  def create_checkout
    @subscription.linkwa_checkouts.create!(
      plan_code: "professional",
      billing_interval: "annual",
      amount_cents: 35_000,
      currency: "USD",
      status: "pending",
      external_payment_link_id: "checkout-link-#{SecureRandom.hex(6)}",
      checkout_url: "https://linkwa.com/pay/test-checkout"
    )
  end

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
