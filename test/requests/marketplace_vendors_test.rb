require "test_helper"

class MarketplaceVendorsTest < ActionDispatch::IntegrationTest
  setup do
    @currency = Currency.create!(
      code: unique_code(3),
      name: "Test Currency",
      symbol: "T"
    )
    @country = Country.create!(
      iso_code: unique_code(2),
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: @currency,
      active: true
    )
    @country.country_currencies.create!(currency: @currency, active: true, is_default: true)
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
      suburb: "Fourways",
      latitude: -26.2041,
      longitude: 28.0473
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

  test "returns a public profile for a verified vendor without exposing private contact details" do
    get "/api/v1/marketplace/vendors/#{@vendor.slug}", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    profile = response.parsed_body.fetch("data")
    assert_equal @vendor.business_name, profile.fetch("name")
    assert_equal @vendor.slug, profile.fetch("slug")
    assert_equal @country.name, profile.dig("country", "name")
    assert_equal @category.slug, profile.fetch("service_categories").first.fetch("slug")
    assert_equal "Johannesburg", profile.fetch("service_areas").first.fetch("city")
    assert_not profile.key?("contact_email")
    assert_not profile.key?("contact_phone")
    assert_equal [], profile.fetch("reviews")
  end

  test "does not expose profiles for unverified vendors" do
    pending = create_vendor(
      name: "Pending Profile Vendor",
      slug: "pending-profile-#{SecureRandom.hex(4)}",
      status: "pending"
    )

    get "/api/v1/marketplace/vendors/#{pending.slug}", as: :json

    assert_response :not_found
  end

  test "sorts verified vendors by average customer rating" do
    organization = Organization.create!(name: "Vendor sorting #{SecureRandom.hex(3)}")
    customer = User.create!(
      email: "sorting-#{SecureRandom.hex(4)}@example.com",
      first_name: "Sorting", last_name: "Customer",
      password: "password123", email_verified_at: Time.current,
      skip_initial_organization_membership: true
    )
    organization.organization_memberships.create!(user: customer, role: "member", status: "active")
    higher_rated = create_vendor(
      name: "Higher Rated Electrical",
      slug: "higher-rated-#{SecureRandom.hex(4)}"
    )

    create_customer_review(@vendor, customer, organization, rating: 3)
    create_customer_review(higher_rated, customer, organization, rating: 5)

    get "/api/v1/marketplace/vendors?sort=rating", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    assert_equal [ higher_rated.id, @vendor.id ],
      response.parsed_body.fetch("data").first(2).map { |vendor| vendor.fetch("id") }
  end

  test "rejects unsupported vendor sorting options" do
    get "/api/v1/marketplace/vendors?sort=unknown", as: :json

    assert_response :bad_request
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

  test "filters vendors by distance using service area coordinates" do
    distant_vendor = create_vendor(
      name: "Pretoria Electrical",
      slug: "pretoria-electrical-#{SecureRandom.hex(4)}"
    )
    distant_vendor.vendor_service_areas.create!(
      country: @country,
      city: "Pretoria",
      latitude: -25.7479,
      longitude: 28.2293
    )

    query = URI.encode_www_form(latitude: -26.2041, longitude: 28.0473, radius_km: 10)
    get "/api/v1/marketplace/vendors?#{query}", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    ids = response.parsed_body.fetch("data").map { |item| item.fetch("id") }

    assert_includes ids, @vendor.id
    assert_not_includes ids, distant_vendor.id
  end

  test "includes a service area's declared coverage radius in distance matching" do
    covered_vendor = create_vendor(
      name: "Midrand Electrical",
      slug: "midrand-electrical-#{SecureRandom.hex(4)}"
    )
    covered_vendor.vendor_service_areas.create!(
      country: @country,
      city: "Midrand",
      latitude: -25.9895,
      longitude: 28.1284,
      coverage_radius_km: 20
    )

    query = URI.encode_www_form(latitude: -26.2041, longitude: 28.0473, radius_km: 10)
    get "/api/v1/marketplace/vendors?#{query}", as: :json

    assert_response :success, "Unexpected response: #{response.status} #{response.body}"
    ids = response.parsed_body.fetch("data").map { |item| item.fetch("id") }

    assert_includes ids, covered_vendor.id
  end

  test "rejects incomplete or invalid distance search parameters" do
    incomplete = URI.encode_www_form(latitude: -26.2, longitude: 28.0)
    get "/api/v1/marketplace/vendors?#{incomplete}", as: :json
    assert_response :bad_request

    invalid = URI.encode_www_form(latitude: 91, longitude: 28.0, radius_km: 10)
    get "/api/v1/marketplace/vendors?#{invalid}", as: :json
    assert_response :bad_request

    excessive = URI.encode_www_form(latitude: -26.2, longitude: 28.0, radius_km: 501)
    get "/api/v1/marketplace/vendors?#{excessive}", as: :json
    assert_response :bad_request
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

  def create_customer_review(vendor, customer, organization, rating:)
    membership = vendor.vendor_memberships.create!(user: customer, role: "owner")
    enquiry = vendor.vendor_enquiries.create!(
      user: customer, organization: organization,
      contact_name: "Sorting Customer", contact_email: customer.email, contact_phone: "+27111222333",
      subject: "Vendor sorting test", message: "Please quote for the requested work."
    )
    quote = enquiry.vendor_quotes.create!(
      vendor_membership: membership, currency: @currency,
      amount_minor_units: 100_000, description: "Test service",
      expires_at: 3.days.from_now
    )
    quote.send_to_customer!
    quote.decide!(decision: "accepted")
    work_order = VendorWorkOrder.find_by!(vendor_quote: quote)
    work_order.start!
    work_order.complete!
    work_order.customer_responses.create!(user: customer, response_type: "confirmed")
    VendorReview.create!(
      vendor_work_order: work_order, vendor_business: vendor,
      user: customer, rating: rating, comment: "Verified sorting review"
    )
  end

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
