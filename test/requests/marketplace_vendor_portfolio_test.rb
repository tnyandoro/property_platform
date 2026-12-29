require "test_helper"

class MarketplaceVendorPortfolioTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: currency
    )
    @organization = Organization.create!(name: "Vendor portfolio #{SecureRandom.hex(3)}")
    @owner = create_user("owner")
    @manager = create_user("manager")
    @staff = create_user("staff")
    @vendor = VendorBusiness.create!(
      business_name: "Portfolio Vendor #{SecureRandom.hex(3)}",
      slug: "portfolio-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: "portfolio-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @vendor.vendor_memberships.create!(user: @owner, role: "owner")
    @vendor.vendor_memberships.create!(user: @manager, role: "manager")
    @vendor.vendor_memberships.create!(user: @staff, role: "staff")
  end

  test "public visitors see only published portfolio items for verified vendors" do
    published = create_item(@owner, title: "Solar installation", published: true)
    create_item(@owner, title: "Unpublished project", published: false)

    get public_portfolio_path, as: :json

    assert_response :success
    data = response.parsed_body.fetch("data")
    assert_equal [ published.id ], data.map { |item| item.fetch("id") }
    assert data.first.fetch("photo_url").start_with?("http")
  end

  test "owner and manager can create and publish a portfolio item" do
    authenticate_as_vendor(@manager)
    assert_difference("VendorPortfolioItem.count", 1) do
      post management_portfolio_path,
        params: { title: "Commercial rewiring", description: "Completed office project",
                  completed_on: Date.current.iso8601, position: "1", published: "true",
                  file: image_upload },
        headers: @auth_headers
    end

    assert_response :created, "Unexpected response: #{response.status} #{response.body}"
    item = VendorPortfolioItem.order(:created_at).last
    assert_equal "Commercial rewiring", item.title
    assert item.published?
    assert_equal @manager, item.published_by
  end

  test "staff cannot create portfolio items" do
    authenticate_as_vendor(@staff)
    assert_no_difference("VendorPortfolioItem.count") do
      post management_portfolio_path,
        params: { title: "Unauthorised", file: image_upload },
        headers: @auth_headers
    end
    assert_response :forbidden
  end

  test "non-members cannot read the private portfolio" do
    outsider = create_user("outsider")
    authenticate_as(outsider)
    get management_portfolio_path, headers: @auth_headers, as: :json
    assert_response :forbidden
  end

  test "rejects unsupported uploads" do
    authenticate_as_vendor(@owner)
    upload = Rack::Test::UploadedFile.new(
      StringIO.new("not an image"), "text/plain", original_filename: "notes.txt"
    )
    post management_portfolio_path,
      params: { title: "Bad upload", file: upload },
      headers: @auth_headers
    assert_response :unprocessable_entity
    assert_equal 0, @vendor.vendor_portfolio_items.count
  end

  test "manager can unpublish and delete an item" do
    item = create_item(@owner, title: "Completed roof", published: true)
    authenticate_as_vendor(@manager)

    patch item_path(item), params: { published: "false" }, headers: @auth_headers, as: :json
    assert_response :success
    assert_not item.reload.published?

    assert_difference("VendorPortfolioItem.count", -1) do
      delete item_path(item), headers: @auth_headers
    end
    assert_response :no_content
  end

  private

  def create_item(user, title:, published:)
    item = @vendor.vendor_portfolio_items.new(title: title, position: 0)
    item.photo.attach(image_upload)
    if published
      item.published_at = Time.current
      item.published_by = user
    end
    item.save!
    item
  end

  def image_upload
    Rack::Test::UploadedFile.new(
      StringIO.new(Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j6WQAAAAASUVORK5CYII=")),
      "image/png",
      original_filename: "project.png"
    )
  end

  def create_user(prefix)
    @organization.users.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize, last_name: "User", password: "password123",
      email_verified_at: Time.current, organization_role: "member"
    )
  end

  def authenticate_as_vendor(user)
    post "/api/v1/marketplace/vendor/login",
      params: {
        email: user.email,
        password: "password123",
        vendor_business_id: @vendor.id
      },
      as: :json
    assert_response :created
    @auth_headers = { "Authorization" => "Bearer #{response.parsed_body.fetch('token')}" }
  end

  def authenticate_as(user)
    post api_v1_login_path, params: { email: user.email, password: "password123" }, as: :json
    assert_response :created
    @auth_headers = { "Authorization" => "Bearer #{response.parsed_body.fetch('token')}" }
  end

  def public_portfolio_path
    "/api/v1/marketplace/vendors/#{@vendor.slug}/portfolio"
  end

  def management_portfolio_path
    "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/portfolio"
  end

  def item_path(item)
    "#{management_portfolio_path}/#{item.id}"
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
