require "test_helper"

class TenantNotificationDeliveryJobTest < ActiveJob::TestCase
  setup do
    ActionMailer::Base.deliveries.clear
    @organization = Organization.create!(name: "Notification delivery #{SecureRandom.hex(4)}")
    @admin = create_user("admin", organization_role: "administrator")
    @tenant_user = create_user("tenant")
    @tenant_user.update!(email_verified_at: Time.current)
    party = @organization.parties.create!(party_type: "individual", name: "Notification Tenant")
    account = PartyAccount.create!(
      organization: @organization,
      user: @tenant_user,
      party: party,
      status: "verified",
      verified_by: @admin,
      verified_at: Time.current
    )
    profile = TenantProfile.create!(organization: @organization, party_account: account)
    property = @organization.properties.create!(name: "Notification House", property_type: "residential")
    building = property.buildings.create!(organization: @organization, name: "Main")
    unit = building.units.create!(
      organization: @organization,
      property: property,
      unit_number: "1A",
      unit_type: "residential"
    )
    lease = Lease.create!(
      organization: @organization,
      property: property,
      unit: unit,
      tenant: party,
      status: "active",
      lease_type: "fixed_term",
      start_date: Date.current,
      end_date: 1.year.from_now.to_date,
      monthly_rent: 5_000,
      rent_currency: "ZAR"
    )
    @notification = TenantNotification.create!(
      organization: @organization,
      tenant_profile: profile,
      lease: lease,
      notification_type: "lease_expiring",
      title: "Lease reminder",
      body: "Your lease is approaching its end date."
    )
  end

  test "sends verified tenant notification email and records delivery" do
    TenantNotificationDeliveryJob.perform_now(@notification.id)

    @notification.reload
    assert_equal "delivered", @notification.email_delivery_status
    assert_not_nil @notification.email_delivered_at
    assert_equal 1, ActionMailer::Base.deliveries.size
    email = ActionMailer::Base.deliveries.last
    assert_equal [ @tenant_user.email ], email.to
    assert_equal "PropaKeep: Lease reminder", email.subject
    assert_equal "tenant-notification/#{@notification.id}", email["X-Resend-Idempotency-Key"].value
    assert_includes email.body.decoded, "Your lease is approaching its end date."
  end

  test "does not send a duplicate when the same delivery job runs again" do
    2.times { TenantNotificationDeliveryJob.perform_now(@notification.id) }

    assert_equal "delivered", @notification.reload.email_delivery_status
    assert_equal 1, ActionMailer::Base.deliveries.size
  end

  test "skips email delivery when tenant email is not verified" do
    @tenant_user.update!(email_verified_at: nil)

    TenantNotificationDeliveryJob.perform_now(@notification.id)

    assert_equal "skipped", @notification.reload.email_delivery_status
    assert_empty ActionMailer::Base.deliveries
  end

  private

  def create_user(prefix, organization_role: "member")
    @organization.users.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: "Test",
      last_name: "User",
      password: "password123",
      organization_role: organization_role
    )
  end
end
