require "test_helper"

class PropertiesTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Acme Properties")
    @user = @organization.users.create!(
      email: "agent@example.com",
      first_name: "Ada",
      last_name: "Agent",
      password: "password123"
    )
    @other_organization = Organization.create!(name: "Other Properties")
    @other_user = @other_organization.users.create!(
      email: "other@example.com",
      first_name: "Owen",
      last_name: "Other",
      password: "password123"
    )
  end

  test "requires authentication" do
    get api_v1_properties_path

    assert_response :unauthorized
  end

  test "allows the configured frontend origin to preflight photo uploads" do
    origin = (ENV["FRONTEND_URL"].presence || "https://property-platform.vercel.app").delete_suffix("/")

    options "/api/v1/properties/photo-property-id/photos", headers: {
      "Origin" => origin,
      "Access-Control-Request-Method" => "POST",
      "Access-Control-Request-Headers" => "authorization,content-type"
    }

    assert_response :ok
    assert_equal origin, response.headers["Access-Control-Allow-Origin"]
  end

  test "creates a property and assigns it to the authenticated user" do
    authenticate_as(@user)

    assert_difference ["Property.count", "PropertyAssignment.count"], 1 do
      post api_v1_properties_path, params: {
        property: { name: "Main Office", property_type: "commercial" }
      }, headers: @auth_headers, as: :json
    end

    assert_response :created
    property = Property.order(:created_at).last
    assert_equal @organization, property.organization
    assert_equal @user, property.property_assignments.last.user
  end

  test "requires authentication to retrieve a property cover photo" do
    property = assigned_property

    get api_v1_photos_path(property)

    assert_response :unauthorized
  end

  test "returns not found when an assigned property has no cover photo" do
    property = assigned_property
    authenticate_as(@user)

    get api_v1_photos_path(property), headers: @auth_headers

    assert_response :not_found
  end

  test "redirects to the saved cover photo URL" do
    property = assigned_property
    photo_url = "https://res.cloudinary.com/example/image/upload/property.jpg"
    property.update!(cover_photo_url: photo_url)
    authenticate_as(@user)

    get api_v1_photos_path(property), headers: @auth_headers

    assert_response :redirect
    assert_redirected_to photo_url
  end

  test "rejects a cover photo URL from an untrusted host" do
    property = assigned_property
    property.update!(cover_photo_url: "https://evil.example/phishing")
    authenticate_as(@user)

    get api_v1_photos_path(property), headers: @auth_headers

    assert_response :not_found
  end

  test "does not expose a cover photo belonging to another user's property" do
    property = @organization.properties.create!(
      name: "Restricted",
      property_type: "residential",
      cover_photo_url: "https://res.cloudinary.com/example/image/upload/private.jpg"
    )
    property.property_assignments.create!(
      organization: @organization,
      user: @other_user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    authenticate_as(@user)

    get api_v1_photos_path(property), headers: @auth_headers

    assert_response :not_found
  end

  test "uploads a cover photo for an assigned property" do
    property = assigned_property
    authenticate_as(@user)
    upload = Rack::Test::UploadedFile.new(
      StringIO.new(Vips::Image.black(1, 1).write_to_buffer(".png")),
      "image/png",
      true,
      original_filename: "property.png"
    )

    assert_difference "ActiveStorage::Blob.count", 1 do
      post "/api/v1/properties/#{property.id}/photos",
           params: { file: upload },
           headers: @auth_headers
    end

    assert_response :success
    photo_url = JSON.parse(response.body).fetch("cover_photo_url")
    assert photo_url.present?
    assert_equal photo_url, property.reload.cover_photo_url
  end

  test "rejects a cover photo whose bytes do not match its declared MIME type" do
    property = assigned_property
    authenticate_as(@user)
    upload = Rack::Test::UploadedFile.new(
      StringIO.new("plain text pretending to be a JPEG"),
      "image/png",
      true,
      original_filename: "property.png"
    )

    assert_no_difference "ActiveStorage::Blob.count" do
      post "/api/v1/properties/#{property.id}/photos",
           params: { file: upload },
           headers: @auth_headers
    end

    assert_response :unprocessable_entity
    assert_equal "Unsupported image file type.", JSON.parse(response.body).fetch("error")
    assert_nil property.reload.cover_photo_url
  end

  test "rejects cover photos above the storage size limit before creating a blob" do
    property = assigned_property
    authenticate_as(@user)
    upload = Rack::Test::UploadedFile.new(
      StringIO.new("x" * (Api::V1::PropertyResourcesController::MAX_PHOTO_UPLOAD_SIZE + 1)),
      "image/jpeg",
      true,
      original_filename: "large-property.jpg"
    )

    assert_no_difference "ActiveStorage::Blob.count" do
      post "/api/v1/properties/#{property.id}/photos",
           params: { file: upload },
           headers: @auth_headers
    end

    assert_response :payload_too_large
    assert_equal Api::V1::PropertyResourcesController::PHOTO_SIZE_ERROR,
                 JSON.parse(response.body).fetch("error")
  end

  test "lists only actively assigned properties in the current organization" do
    visible = @organization.properties.create!(name: "Visible", property_type: "residential")
    visible.property_assignments.create!(
      organization: @organization,
      user: @user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    @organization.properties.create!(name: "Unassigned", property_type: "residential")
    cross_tenant = @other_organization.properties.create!(name: "Other", property_type: "residential")
    cross_tenant.property_assignments.create!(
      organization: @other_organization,
      user: @other_user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )

    authenticate_as(@user)
    get api_v1_properties_path, headers: @auth_headers

    assert_response :success
    names = JSON.parse(response.body).pluck("name")
    assert_equal ["Visible"], names
  end

  test "does not allow access to a property assigned to another user" do
    property = @organization.properties.create!(name: "Restricted", property_type: "residential")
    property.property_assignments.create!(
      organization: @organization,
      user: @other_user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )

    authenticate_as(@user)
    get api_v1_property_path(property), headers: @auth_headers

    assert_response :not_found
  end

  test "updates and deletes an assigned property" do
    property = @organization.properties.create!(name: "Old Name", property_type: "residential")
    property.property_assignments.create!(
      organization: @organization,
      user: @user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    authenticate_as(@user)

    patch api_v1_property_path(property), params: {
      property: { name: "New Name" }
    }, headers: @auth_headers, as: :json
    assert_response :success
    assert_equal "New Name", property.reload.name

    delete api_v1_property_path(property), headers: @auth_headers
    assert_response :no_content
    assert_not Property.exists?(property.id)
  end

  test "returns the property portfolio resources" do
    property = assigned_property
    property.maintenance_requests.create!(
      organization: @organization,
      reported_by: @user,
      title: "Portfolio repair",
      priority: "high",
      classification: "wear_and_tear",
      estimated_cost: 125,
      reported_at: Time.current
    )
    authenticate_as(@user)

    get api_v1_portfolio_path(property), headers: @auth_headers

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal property.id, payload.dig("property", "id")
    assert payload.key?("buildings")
    assert payload.key?("units")
    assert payload.key?("rooms")
    assert payload.key?("items")
    assert payload.key?("ownership")
    assert payload.key?("assignments")
    assert payload.key?("inspections")
    maintenance = payload.fetch("maintenance").sole
    assert_equal "wear_and_tear", maintenance.fetch("classification")
    assert_equal "pending_review", maintenance.fetch("responsibility_status")
    assert_nil maintenance.fetch("responsibility_reviewed_at")
    assert_equal "ZAR", maintenance.fetch("currency")
    assert_equal "125.0", maintenance.fetch("estimated_cost")
    assert_empty maintenance.fetch("cost_allocations")
    assert_empty maintenance.fetch("financial_entries")
  end

  test "does not expose ownership records through the portfolio to non-managers" do
    property = assigned_property
    party = @organization.parties.create!(name: "Confidential Owner", party_type: "individual")
    property.property_ownerships.create!(
      organization: @organization,
      party: party,
      ownership_percentage: 100,
      start_date: "2020-01-01"
    )
    inspector = @organization.users.create!(
      email: "portfolio.inspector@example.com",
      first_name: "Ira",
      last_name: "Inspector",
      password: "password123"
    )
    property.property_assignments.create!(
      organization: @organization,
      user: inspector,
      assignment_type: "inspector",
      starts_at: 1.hour.ago
    )
    authenticate_as(inspector)

    get api_v1_portfolio_path(property), headers: @auth_headers

    assert_response :success
    assert_empty JSON.parse(response.body).fetch("ownership")

    get api_v1_ownership_path(property), headers: @auth_headers
    assert_response :forbidden
  end

  test "returns nested resources only for an assigned property" do
    property = assigned_property
    authenticate_as(@user)

    get api_v1_buildings_path(property), headers: @auth_headers
    assert_response :success

    get api_v1_units_path(property), headers: @auth_headers
    assert_response :success

    get api_v1_inspections_path(property), headers: @auth_headers
    assert_response :success

    get api_v1_ownership_path(property), headers: @auth_headers
    assert_response :success

    get api_v1_assignments_path(property), headers: @auth_headers
    assert_response :success
  end

  test "does not expose nested resources for another tenant" do
    property = @other_organization.properties.create!(name: "Other Property", property_type: "residential")
    property.property_assignments.create!(
      organization: @other_organization,
      user: @other_user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    authenticate_as(@user)

    get api_v1_portfolio_path(property), headers: @auth_headers

    assert_response :not_found
  end

  test "blocks cross-organisation access to property-scoped resource collections" do
    foreign_property = @other_organization.properties.create!(name: "Foreign Property", property_type: "residential")
    foreign_property.property_assignments.create!(
      organization: @other_organization,
      user: @other_user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    authenticate_as(@user)

    [
      api_v1_portfolio_path(foreign_property),
      api_v1_buildings_path(foreign_property),
      api_v1_units_path(foreign_property),
      api_v1_rooms_path(foreign_property),
      api_v1_inspections_path(foreign_property),
      api_v1_leases_path(foreign_property),
      api_v1_maintenance_requests_path(foreign_property),
      api_v1_maintenance_schedules_path(foreign_property),
      api_v1_ownership_path(foreign_property),
      api_v1_assignments_path(foreign_property)
    ].each do |path|
      get path, headers: @auth_headers
      assert_response :not_found, "Expected #{path} to be inaccessible across organisations"
    end
  end

  test "blocks writes through a foreign organisation property identifier" do
    foreign_property = @other_organization.properties.create!(name: "Foreign Property", property_type: "residential")
    authenticate_as(@user)

    assert_no_difference ["Building.count", "Unit.count", "Inspection.count", "Lease.count"] do
      post api_v1_buildings_path(foreign_property),
        params: { building: { name: "Injected Building", building_type: "residential" } },
        headers: @auth_headers,
        as: :json
      assert_response :not_found

      post api_v1_inspections_path(foreign_property),
        params: { inspection: { inspection_type: "move_in", scheduled_on: Date.current } },
        headers: @auth_headers,
        as: :json
      assert_response :not_found
    end
  end

  private

  def assigned_property
    property = @organization.properties.create!(name: "Assigned Property", property_type: "residential")
    property.property_assignments.create!(
      organization: @organization,
      user: @user,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    property
  end

  def authenticate_as(user)
    post api_v1_login_path, params: {
      email: user.email,
      password: "password123"
    }, as: :json
    assert_response :created
    token = JSON.parse(response.body).fetch("token")
    @auth_headers = { "Authorization" => "Bearer #{token}" }
  end
end