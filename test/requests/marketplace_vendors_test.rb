require "test_helper"

class MarketplaceVendorsTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(
      code: unique_code(3),
      name: "Test Currency",
      symbol: "T"
    )
    @country = Country.create!(
      iso_code: unique_code(2),
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency,
      active: true
    )
    @category = ServiceCategory.create!(
      name: "Test Electrical",
      slug: "test-electrical-#{SecureRandom.hex(4)}",
      position: 1,
      active: true
    )
    @vendor = create_vendor(
      name: "Fourways Electrical",
      slug: "fourways-electrical-#{SecureRandom.hex(4)}",
      description: "Residential electrical repairs"
    )
    @vendor.vendor_service_categories.create!(service_category: @category)
    @vendor.vendor_service_areas.create!(
      country: @country,
      region: "Gauteng",
      city: "Johannesburg",
      suburb: "Fourways"
    )
  end

  test "allows unauthenticated access and returns verified vendors" do
    pending = create_vendor(
      name: "Pending Electrical",
      slug: "pending-electrical-#{SecureRandom.hex(4)}",
      status: "pending"
    )

    get "/api/v1/marketplace/vendors", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    body = response.parsed_body

    assert_equal [ @vendor.id ], body.fetch("data").map { |item| item.fetch("id") }
    assert_not_includes body.fetch("data").map { |item| item.fetch("id") }, pending.id
    assert_equal 1, body.fetch("meta").fetch("total_count")
  end

  test "filters vendors by text category and service location" do
    query = URI.encode_www_form(
      q: "electrical",
      category: @category.slug,
      country: @country.iso_code.downcase,
      city: "JOHANNESBURG",
      suburb: "Fourways"
    )
    get "/api/v1/marketplace/vendors?#{query}", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    results = response.parsed_body.fetch("data")

    assert_equal [ @vendor.id ], results.map { |item| item.fetch("id") }
    assert_equal @category.slug,
      results.first.fetch("service_categories").first.fetch("slug")
    assert_equal "Fourways",
      results.first.fetch("service_areas").first.fetch("suburb")
  end

  test "includes vendors assigned to active subcategories when filtering by parent category" do
    child = ServiceCategory.create!(
      name: "Test Domestic wiring",
      slug: "test-domestic-wiring-#{SecureRandom.hex(4)}",
      position: 1,
      active: true,
      parent: @category
    )
    child_vendor = create_vendor(
      name: "Child Category Electrical",
      slug: "child-category-electrical-#{SecureRandom.hex(4)}"
    )
    child_vendor.vendor_service_categories.create!(service_category: child)

    query = URI.encode_www_form(category: @category.slug)
    get "/api/v1/marketplace/vendors?#{query}", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    assert_includes response.parsed_body.fetch("data").map { |item| item.fetch("id") }, child_vendor.id
  end

  test "paginates results and caps page size" do
    query = URI.encode_www_form(page: 1, per_page: 500)
    get "/api/v1/marketplace/vendors?#{query}", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    assert_equal 50, response.parsed_body.fetch("meta").fetch("per_page")
  end

  test "rejects invalid pagination values" do
    query = URI.encode_www_form(page: "zero")
    get "/api/v1/marketplace/vendors?#{query}", as: :json

    assert_response :bad_request, "Unexpected response: #{response.status} #{response.body}"
  end

  private

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end

  def create_vendor(name:, slug:, description: nil, status: "verified")
    VendorBusiness.create!(
      business_name: name,
      slug: slug,
      description: description,
      business_type: "sole_trader",
      country: @country,
      contact_email: "#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789",
      status: status,
      verified_at: status == "verified" ? Time.current : nil
    )
  end
end
