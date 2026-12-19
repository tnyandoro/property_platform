require "test_helper"

class SubscriptionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Billing organisation #{SecureRandom.hex(4)}")
    @administrator = @organization.users.create!(
      email: "billing-admin-#{SecureRandom.hex(4)}@example.com",
      first_name: "Billing",
      last_name: "Admin",
      password: "password123",
      organization_role: "administrator",
      email_verified_at: Time.current
    )
    @subscription = @organization.create_organization_subscription!(
      plan_code: "growth",
      status: "active",
      billing_interval: "monthly",
      currency: "USD",
      price_cents: 1_500,
      current_period_starts_at: 1.day.ago,
      current_period_ends_at: 29.days.from_now,
      payment_provider: "linkwa"
    )
    @subscription.linkwa_payments.create!(
      payment_reference: "PAY-#{SecureRandom.hex(6)}",
      receipt_id: "REC-123",
      external_payment_link_id: "LINK-123",
      amount_cents: 1_500,
      currency: "USD",
      status: "paid",
      paid_at: Time.current
    )
    post "/api/v1/login", params: {
      email: @administrator.email,
      password: "password123",
      workspace: "management"
    }, as: :json
    @token = response.parsed_body.fetch("token")
  end

  test "subscription details include billing period, payment history and administrator permissions" do
    get "/api/v1/subscription", headers: { "Authorization" => "Bearer #{@token}" }

    assert_response :success
    subscription = response.parsed_body.fetch("subscription")
    assert_equal "growth", subscription.fetch("plan_code")
    assert_equal "active", subscription.fetch("status")
    assert_equal true, subscription.fetch("can_manage_billing")
    assert_equal @subscription.current_period_ends_at.iso8601(3), subscription.fetch("current_period_ends_at")
    assert_equal 1, subscription.fetch("payments").length
    assert_equal "paid", subscription.dig("payments", 0, "status")
    assert_equal 1_500, subscription.dig("payments", 0, "amount_cents")
  end
end
