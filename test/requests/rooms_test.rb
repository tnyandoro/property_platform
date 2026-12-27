require "test_helper"

class RoomsTest < ActionDispatch::IntegrationTest
  setup do
    @organization = Organization.create!(name: "Room Registry")
    @manager = @organization.users.create!(
      email: "room.manager@example.com",
      first_name: "Rae",
      last_name: "Manager",
      password: "password123"
    )
    @property = @organization.properties.create!(name: "Room Property", property_type: "residential")
    @building = @property.buildings.create!(organization: @organization, name: "Main")
    @unit = @building.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "1",
      unit_type: "residential"
    )
    @property.property_assignments.create!(
      organization: @organization,
      user: @manager,
      assignment_type: "manager",
      starts_at: 1.hour.ago
    )
    authenticate_as(@manager)
  end

  test "creates a room within the selected property, building and unit" do
    assert_difference "Room.count", 1 do
      post rooms_path,
           params: { room: valid_room_params },
           headers: @auth_headers,
           as: :json
    end

    assert_response :created
    payload = JSON.parse(response.body)
    room = Room.order(:created_at).last
    assert_equal @property.id, room.property_id
    assert_equal @building.id, room.building_id
    assert_equal @unit.id, room.unit_id
    assert_equal "Bedroom 1", payload.fetch("room_name")
    assert_equal "bedroom", payload.fetch("room_type")
    assert_equal 2, payload.fetch("floor_number")
  end

  test "lists rooms belonging to the selected property" do
    room = @unit.rooms.create!(
      organization: @organization,
      property: @property,
      building: @building,
      room_name: "Kitchen",
      room_type: "kitchen"
    )

    get rooms_path, headers: @auth_headers

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal [room.id], payload.map { |record| record.fetch("id") }
    assert_equal @unit.id, payload.first.fetch("unit_id")
  end

  test "rejects a unit that belongs to a different building" do
    other_building = @property.buildings.create!(organization: @organization, name: "Annex")
    other_unit = other_building.units.create!(
      organization: @organization,
      property: @property,
      unit_number: "2",
      unit_type: "residential"
    )

    assert_no_difference "Room.count" do
      post rooms_path,
           params: { room: valid_room_params.merge(unit_id: other_unit.id) },
           headers: @auth_headers,
           as: :json
    end

    assert_response :unprocessable_entity
    assert_equal "The selected unit does not belong to the selected building.",
                 JSON.parse(response.body).fetch("error")
  end

  test "rejects a unit belonging to another property" do
    other_property = @organization.properties.create!(name: "Other Property", property_type: "residential")
    other_building = other_property.buildings.create!(organization: @organization, name: "Other")
    other_unit = other_building.units.create!(
      organization: @organization,
      property: other_property,
      unit_number: "9",
      unit_type: "residential"
    )

    assert_no_difference "Room.count" do
      post rooms_path,
           params: { room: valid_room_params.merge(unit_id: other_unit.id) },
           headers: @auth_headers,
           as: :json
    end

    assert_response :not_found
  end

  test "only an active property manager can create rooms" do
    staff = @organization.users.create!(
      email: "room.staff@example.com",
      first_name: "Sam",
      last_name: "Staff",
      password: "password123"
    )
    @property.property_assignments.create!(
      organization: @organization,
      user: staff,
      assignment_type: "inspector",
      starts_at: 1.hour.ago
    )
    authenticate_as(staff)

    assert_no_difference "Room.count" do
      post rooms_path,
           params: { room: valid_room_params },
           headers: @auth_headers,
           as: :json
    end

    assert_response :forbidden
  end

  test "a newly created room is included in the inspection checklist" do
    post rooms_path,
         params: { room: valid_room_params },
         headers: @auth_headers,
         as: :json
    assert_response :created

    inspection = @organization.inspections.create!(
      property: @property,
      inspector: @manager,
      inspection_type: "move_in",
      status: "draft"
    )

    get "/api/v1/properties/#{@property.id}/inspections/#{inspection.id}",
        headers: @auth_headers

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 1, payload.fetch("rooms").length
    assert_equal "Bedroom 1", payload.dig("rooms", 0, "room_name")
    assert_operator payload.dig("rooms", 0, "items").length, :>, 1
  end

  test "creates the building and unit needed to set up a property's rooms" do
    post "/api/v1/properties/#{@property.id}/buildings",
         params: { building: { name: "Annex", building_type: "residential" } },
         headers: @auth_headers,
         as: :json

    assert_response :created
    building_id = JSON.parse(response.body).fetch("id")

    post "/api/v1/properties/#{@property.id}/units",
         params: {
           unit: {
             building_id: building_id,
             unit_number: "2",
             unit_type: "residential",
             bedrooms: 2,
             bathrooms: 1
           }
         },
         headers: @auth_headers,
         as: :json

    assert_response :created
    payload = JSON.parse(response.body)
    assert_equal building_id, payload.fetch("building_id")
    assert_equal @property.id, Unit.find(payload.fetch("id")).property_id
  end

  test "does not create a unit in the property using another property's building" do
    other_property = @organization.properties.create!(name: "Other property", property_type: "residential")
    other_building = other_property.buildings.create!(organization: @organization, name: "Other building")

    assert_no_difference "Unit.count" do
      post "/api/v1/properties/#{@property.id}/units",
           params: {
             unit: {
               building_id: other_building.id,
               unit_number: "other",
               unit_type: "residential"
             }
           },
           headers: @auth_headers,
           as: :json
    end

    assert_response :not_found
  end

  test "updates a room's checklist details without changing its property association" do
    room = @unit.rooms.create!(
      organization: @organization,
      property: @property,
      building: @building,
      room_name: "Bedroom",
      room_type: "bedroom"
    )

    patch "/api/v1/properties/#{@property.id}/rooms/#{room.id}",
          params: {
            room: {
              room_name: "Main bedroom",
              room_type: "bedroom",
              floor_number: 1,
              floor_area: 18
            }
          },
          headers: @auth_headers,
          as: :json

    assert_response :success
    assert_equal "Main bedroom", room.reload.room_name
    assert_equal @property.id, room.property_id
    assert_equal 18, room.floor_area
  end

  test "only an active property manager can create buildings and units or edit rooms" do
    staff = @organization.users.create!(
      email: "room.inspector@example.com",
      first_name: "Ian",
      last_name: "Inspector",
      password: "password123"
    )
    @property.property_assignments.create!(
      organization: @organization,
      user: staff,
      assignment_type: "inspector",
      starts_at: 1.hour.ago
    )
    authenticate_as(staff)
    room = @unit.rooms.create!(
      organization: @organization,
      property: @property,
      building: @building,
      room_name: "Bedroom",
      room_type: "bedroom"
    )

    assert_no_difference "Building.count" do
      post "/api/v1/properties/#{@property.id}/buildings",
           params: { building: { name: "Restricted building" } },
           headers: @auth_headers,
           as: :json
    end
    assert_response :forbidden

    assert_no_difference "Unit.count" do
      post "/api/v1/properties/#{@property.id}/units",
           params: { unit: { building_id: @building.id, unit_number: "restricted" } },
           headers: @auth_headers,
           as: :json
    end
    assert_response :forbidden

    patch "/api/v1/properties/#{@property.id}/rooms/#{room.id}",
          params: { room: { room_name: "Unauthorized edit" } },
          headers: @auth_headers,
          as: :json
    assert_response :forbidden
    assert_equal "Bedroom", room.reload.room_name
  end

  private

  def rooms_path
    "/api/v1/properties/#{@property.id}/rooms"
  end

  def valid_room_params
    {
      building_id: @building.id,
      unit_id: @unit.id,
      room_name: "Bedroom 1",
      room_type: "bedroom",
      floor_number: 2,
      floor_area: 16
    }
  end

  def authenticate_as(user)
    user.update!(email_verified_at: Time.current) if user.email_verified_at.nil?
    post api_v1_login_path, params: { email: user.email, password: "password123" }, as: :json
    assert_response :created
    @auth_headers = { "Authorization" => "Bearer #{JSON.parse(response.body).fetch('token')}" }
  end
end
