require "test_helper"

class LinkwaCheckoutsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Linkwa checkout organisation #{SecureRandom.hex(4)}")

    @administrator = @organization.users.create!(
      email: "checkout-admin-#{SecureRandom.hex(4)}@example.com",
      first_name: "Checkout",
      last_name: "Admin",
      password: "password123",
      organization_role: "administrator"
    )

    @member = @organization.users.create!(
      email: "checkout-member-#{SecureRandom.hex(4)}@example.com",
      first_name: "Checkout",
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

    @admin_token = login_as(@administrator)
    @member_token = login_as(@member)
  end

  test "creates a checkout reservation and stores the Linkwa payment link" do
    client = successful_linkwa_client

    with_linkwa_client(client) do
      post_checkout(
        plan_code: "professional",
        billing_interval: "annual"
      )
    end

    assert_response :created

    body = response.parsed_body
    checkout = @subscription.linkwa_checkouts.find(body.fetch("checkout_id"))

    assert_equal "pending", body.fetch("status")
    assert_equal "https://sandbox.linkwa.co.zw/checkout/test-123", body.fetch("checkout_url")
    assert_equal 35_000, body.fetch("amount_cents")
    assert_equal "USD", body.fetch("currency")

    assert_equal "professional", checkout.plan_code
    assert_equal "annual", checkout.billing_interval
    assert_equal 35_000, checkout.amount_cents
    assert_equal "USD", checkout.currency
    assert_equal "pending", checkout.status
    assert_equal "external-link-123", checkout.external_payment_link_id
    assert_not_nil checkout.provider_created_at

    # A checkout link alone must not change subscription entitlements.
    assert_equal "growth", @subscription.reload.plan_code
    assert_equal "trialing", @subscription.status
  end

  test "does not create another checkout while an existing checkout is open" do
    existing = @subscription.linkwa_checkouts.create!(
      plan_code: "growth",
      billing_interval: "monthly",
      amount_cents: 1_500,
      currency: "USD",
      status: "pending",
      external_payment_link_id: "existing-link-123",
      checkout_url: "https://linkwa.example/existing"
    )

    post_checkout(plan_code: "professional", billing_interval: "annual")

    assert_response :conflict
    assert_equal existing.checkout_url, response.parsed_body.fetch("checkout_url")
    assert_equal existing.id, response.parsed_body.fetch("checkout_id")
    assert_equal 1, @subscription.linkwa_checkouts.count
  end

  test "expires an old checkout and creates a fresh checkout" do
    existing = @subscription.linkwa_checkouts.create!(
      plan_code: "professional",
      billing_interval: "annual",
      amount_cents: 35_000,
      currency: "USD",
      status: "pending",
      external_payment_link_id: "expired-link-123",
      checkout_url: "https://linkwa.example/expired",
      expires_at: 1.minute.ago
    )

    with_linkwa_client(successful_linkwa_client) do
      post_checkout(plan_code: "professional", billing_interval: "annual")
    end

    assert_response :created
    assert_equal "expired", existing.reload.status

    new_checkout = @subscription.linkwa_checkouts.find(
      response.parsed_body.fetch("checkout_id")
    )
    assert_not_equal existing.id, new_checkout.id
    assert_equal "pending", new_checkout.status
    assert_operator new_checkout.expires_at, :>, Time.current
    assert_equal 2, @subscription.linkwa_checkouts.count
  end

  test "marks the reservation failed when Linkwa returns an error" do
    client = Object.new
    client.define_singleton_method(:create_payment_link) do |**_arguments|
      raise Linkwa::Client::Error, "Provider unavailable"
    end

    with_linkwa_client(client) do
      post_checkout(plan_code: "professional", billing_interval: "annual")
    end

    assert_response :bad_gateway

    checkout = @subscription.linkwa_checkouts.order(:created_at).last
    assert_equal "failed", checkout.status
    assert_equal "Provider unavailable", checkout.failure_reason
    assert_equal "growth", @subscription.reload.plan_code
    assert_equal "trialing", @subscription.status
  end

  test "rejects checkout when the organisation has no subscription" do
    @subscription.destroy!

    post_checkout(plan_code: "professional", billing_interval: "annual")

    assert_response :conflict
    assert_equal "Start a subscription trial before purchasing.",
      response.parsed_body.fetch("error")
    assert_equal 0, LinkwaCheckout.where(
      organization_subscription_id: @subscription.id
    ).count
  end

  test "marks the reservation failed when Linkwa returns an incomplete response" do
    client = Object.new
    client.define_singleton_method(:create_payment_link) do |**_arguments|
      {
        "product" => {
          "checkout_url" => "https://sandbox.linkwa.co.zw/checkout/incomplete"
        }
      }
    end

    with_linkwa_client(client) do
      post_checkout(plan_code: "professional", billing_interval: "annual")
    end

    assert_response :bad_gateway

    checkout = @subscription.linkwa_checkouts.order(:created_at).last
    assert_equal "failed", checkout.status
    assert_match "Incomplete Linkwa response", checkout.failure_reason
    assert_equal "growth", @subscription.reload.plan_code
    assert_equal "trialing", @subscription.status
  end

  test "rejects an invalid plan without creating a reservation" do
    post_checkout(plan_code: "unknown", billing_interval: "monthly")

    assert_response :unprocessable_entity
    assert_equal 0, @subscription.linkwa_checkouts.count
  end

  test "rejects a non-administrator" do
    post "/api/v1/subscription/linkwa_checkout",
      params: {
        plan_code: "professional",
        billing_interval: "annual"
      },
      headers: { "Authorization" => "Bearer #{@member_token}" },
      as: :json

    assert_response :forbidden
    assert_equal 0, @subscription.linkwa_checkouts.count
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

  def post_checkout(plan_code:, billing_interval:)
    post "/api/v1/subscription/linkwa_checkout",
      params: {
        plan_code: plan_code,
        billing_interval: billing_interval
      },
      headers: { "Authorization" => "Bearer #{@admin_token}" },
      as: :json
  end


  def with_linkwa_client(client)
    original_new = Linkwa::Client.method(:new)
    Linkwa::Client.singleton_class.define_method(:new) { client }
    yield
  ensure
    Linkwa::Client.singleton_class.define_method(:new, original_new) if original_new
  end

  def successful_linkwa_client
    client = Object.new
    client.define_singleton_method(:create_payment_link) do |**_arguments|
      {
        "product" => {
          "external_payment_link_id" => "external-link-123",
          "checkout_url" => "https://sandbox.linkwa.co.zw/checkout/test-123"
        }
      }
    end
    client
  end
end
