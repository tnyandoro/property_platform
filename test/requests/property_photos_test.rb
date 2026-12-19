require "test_helper"

class PropertyPhotosTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Property Photos #{SecureRandom.hex(4)}")
    @inspector = @organization.users.create!(
      email: "photo-inspector-#{SecureRandom.hex(4)}@example.com",
      first_name: "Ira",
      last_name: "Inspector",
      password: "password123"
    )
    @manager = @organization.users.create!(
      email: "photo-manager-#{SecureRandom.hex(4)}@example.com",
      first_name: "Mara",
      last_name: "Manager",
      password: "password123"
    )
    @property = @organization.properties.create!(
      name: "Photo House",
      property_type: "residential"
    )
    @property.property_assignments.create!(
      organization: @organization,
      user: @inspector,
      assignment_type: "inspector",
      starts_at: 1.hour.ago
    )
    @property.property_assignments.create!(
      organization: @organization,
      user: @manager,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    authenticate_as(@inspector)
  end

  test "assigned inspector cannot replace the property cover photo" do
    assert_no_changes -> { @property.reload.cover_photo_url } do
      post photos_path, headers: @auth_headers
    end

    assert_response :forbidden
  end

  test "active property manager reaches the cover photo upload validation" do
    authenticate_as(@manager)

    post photos_path, headers: @auth_headers

    assert_response :bad_request
    assert_equal "file param is required", JSON.parse(response.body).fetch("error")
  end

  private

  def photos_path
    "/api/v1/properties/#{@property.id}/photos"
  end

  def authenticate_as(user)
    user.update!(email_verified_at: Time.current) if user.email_verified_at.nil?
    post api_v1_login_path,
      params: { email: user.email, password: "password123" },
      as: :json
    assert_response :created
    @auth_headers = { "Authorization" => "Bearer #{JSON.parse(response.body).fetch('token')}" }
  end
end
