require "test_helper"

class MarketplaceVendorTeamActivityTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999", default_currency: currency)
    @owner = create_user("owner")
    @business = VendorBusiness.create!(
      business_name: "Activity Vendor #{SecureRandom.hex(3)}",
      slug: "activity-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: @owner.email, contact_phone: "+27123456789", status: "pending"
    )
    @owner_membership = @business.vendor_memberships.create!(user: @owner, role: "owner")
  end

  test "owner can view recent team activity" do
    staff = create_user("staff")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")
    event = VendorTeamActivityEvent.record!(
      vendor_business: @business, actor: @owner, event_type: "member_added",
      subject: membership, metadata: { "email" => staff.email, "role" => "staff" }
    )

    get activity_path, headers: bearer_headers(@owner_membership), as: :json

    assert_response :success, response.body
    item = response.parsed_body.fetch("data").first
    assert_equal event.id, item.fetch("id")
    assert_equal "member_added", item.fetch("event_type")
    assert_equal "VendorMembership", item.fetch("subject_type")
    assert_equal membership.id, item.fetch("subject_id")
    assert_equal "Owner Account", item.fetch("actor_name")
  end

  test "owner can filter activity by event type" do
    create_activity("member_added", "added@example.com")
    create_activity("invitation_sent", "invited@example.com")

    get "#{activity_path}?event_type=invitation_sent",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :success, response.body
    events = response.parsed_body.fetch("data")
    assert_equal 1, events.length
    assert_equal "invitation_sent", events.first.fetch("event_type")
  end

  test "owner can search activity by email or actor name" do
    create_activity("member_added", "find-me@example.com")

    get "#{activity_path}?query=find-me",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :success, response.body
    assert_equal "find-me@example.com", response.parsed_body.fetch("data").first.dig("metadata", "email")
  end

  test "owner can filter activity by inclusive date range" do
    older = create_activity("member_added", "older@example.com")
    older.update!(occurred_at: 3.days.ago)
    recent = create_activity("invitation_sent", "recent@example.com")
    recent.update!(occurred_at: 1.day.ago)

    get "#{activity_path}?start_date=#{2.days.ago.to_date}&end_date=#{Date.current}",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :success, response.body
    events = response.parsed_body.fetch("data")
    assert_equal [ recent.id ], events.map { |event| event.fetch("id") }
  end

  test "invalid activity date filters return unprocessable entity" do
    get "#{activity_path}?start_date=not-a-date",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :unprocessable_entity
    assert_equal "Dates must use YYYY-MM-DD format", response.parsed_body.fetch("error")
  end

  test "activity date range rejects a start date after its end date" do
    get "#{activity_path}?start_date=#{Date.current}&end_date=#{1.day.ago.to_date}",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :unprocessable_entity
  end

  test "unknown event type returns no activity" do
    create_activity("member_added", "added@example.com")

    get "#{activity_path}?event_type=unknown",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :success, response.body
    assert_empty response.parsed_body.fetch("data")
  end

  test "owner can paginate team activity" do
    3.times { |index| create_activity("member_added", "member-" + index.to_s + "@example.com") }

    get "#{activity_path}?page=2&per_page=2",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :success, response.body
    assert_equal 1, response.parsed_body.fetch("data").length
    assert_equal(
      { "current_page" => 2, "per_page" => 2, "total_count" => 3, "total_pages" => 2 },
      response.parsed_body.fetch("pagination")
    )
  end

  test "activity pagination clamps page size to one hundred" do
    get "#{activity_path}?per_page=500",
      headers: bearer_headers(@owner_membership), as: :json

    assert_response :success, response.body
    assert_equal 100, response.parsed_body.dig("pagination", "per_page")
  end

  test "owner can export filtered team activity as CSV" do
    create_activity("member_added", "export-me@example.com")
    create_activity("invitation_sent", "other@example.com")

    get "#{activity_path}/export?event_type=member_added&query=export-me",
      headers: bearer_headers(@owner_membership)

    assert_response :success
    assert_equal "text/csv", response.media_type
    assert_includes response.body, "export-me@example.com"
    refute_includes response.body, "other@example.com"
    assert_match(/attachment; filename=.*team-activity\.csv/, response.headers.fetch("Content-Disposition"))
  end

  test "staff cannot export team activity" do
    staff = create_user("staff-export")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")

    get "#{activity_path}/export", headers: bearer_headers(membership)

    assert_response :forbidden
  end

  test "staff cannot view team activity" do
    staff = create_user("staff-reader")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")

    get activity_path, headers: bearer_headers(membership), as: :json

    assert_response :forbidden
  end

  private

  def create_activity(event_type, email)
    staff = create_user("activity")
    membership = @business.vendor_memberships.create!(user: staff, role: "staff")
    VendorTeamActivityEvent.record!(
      vendor_business: @business, actor: @owner, event_type: event_type,
      subject: membership, metadata: { "email" => email, "role" => "staff" }
    )
  end

  def activity_path
    "/api/v1/marketplace/vendor_businesses/#{@business.id}/team_activity"
  end

  def create_user(prefix)
    User.create!(
      first_name: prefix.titleize, last_name: "Account",
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      password: "SecurePass123!", password_confirmation: "SecurePass123!",
      email_verified_at: Time.current
    )
  end

  def bearer_headers(membership)
    payload = {
      token_id: SecureRandom.uuid, issued_at: Time.current.to_f,
      expires_at: 24.hours.from_now.to_i, user_id: membership.user_id,
      workspace: "vendor", vendor_business_id: @business.id,
      vendor_membership_id: membership.id
    }
    token = Rails.application.message_verifier(:authentication).generate(
      payload, purpose: :access_token, expires_in: 24.hours
    )
    { "Authorization" => "Bearer #{token}" }
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
