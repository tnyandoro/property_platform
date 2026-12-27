require "test_helper"

class ExpireVendorTeamInvitationsJobTest < ActiveJob::TestCase
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: currency)
    @owner = User.create!(
      first_name: "Vendor", last_name: "Owner",
      email: "owner-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!",
      email_verified_at: Time.current
    )
    @business = VendorBusiness.create!(
      business_name: "Expiry Vendor #{SecureRandom.hex(3)}",
      slug: "expiry-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: @owner.email, contact_phone: "+27123456789", status: "pending"
    )
    @expired = create_invitation("expired@example.com", expires_at: 1.minute.ago)
    @pending = create_invitation("pending@example.com", expires_at: 1.day.from_now)
    @accepted = create_invitation("accepted@example.com", expires_at: 1.minute.ago, status: "accepted")
  end

  test "expires due pending invitations and records an automated activity event" do
    run_at = Time.current

    ExpireVendorTeamInvitationsJob.perform_now(run_at)

    assert_equal "expired", @expired.reload.status
    assert_in_delta run_at, @expired.expired_at, 1.second
    assert_equal "pending", @pending.reload.status
    assert_equal "accepted", @accepted.reload.status

    event = @business.vendor_team_activity_events.find_by!(event_type: "invitation_expired")
    assert_nil event.actor_id
    assert_equal "VendorTeamInvitation", event.subject_type
    assert_equal @expired.id, event.subject_id
    assert_equal(
      { "email" => @expired.email, "role" => @expired.role, "expires_at" => @expired.expires_at.iso8601 },
      event.metadata
    )
  end

  test "repeated runs do not create duplicate expiry events" do
    2.times { ExpireVendorTeamInvitationsJob.perform_now }

    assert_equal 1, @business.vendor_team_activity_events.where(event_type: "invitation_expired").count
  end

  private

  def create_invitation(email, expires_at:, status: "pending")
    VendorTeamInvitation.create!(
      vendor_business: @business, invited_by: @owner, email: email,
      role: "staff", token_digest: Digest::SHA256.hexdigest(SecureRandom.hex(32)),
      status: status, expires_at: expires_at
    )
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
