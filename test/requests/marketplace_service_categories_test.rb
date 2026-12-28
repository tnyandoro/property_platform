
require "test_helper"

class MarketplaceServiceCategoriesTest < ActionDispatch::IntegrationTest
  test "allows unauthenticated access to service categories" do
    category = create_category(
      name: "Test Electrical services",
      slug: unique_slug("electrical-services"),
      position: 1
    )

    get "/api/v1/marketplace/service_categories", as: :json

    assert_response :success
    assert response.parsed_body.any? { |item| item.fetch("slug") == category.slug }
  end

  test "returns active categories in configured order" do
    plumbing = create_category(
      name: "Test Plumbing",
      slug: unique_slug("plumbing"),
      position: 2
    )
    electrical = create_category(
      name: "Test Electrical services",
      slug: unique_slug("electrical-services"),
      position: 1
    )
    create_category(
      name: "Test Inactive category",
      slug: unique_slug("inactive-category"),
      position: 0,
      active: false
    )

    get "/api/v1/marketplace/service_categories", as: :json

    assert_response :success

    categories = response.parsed_body
    test_slugs = categories
      .select { |category| category.fetch("slug").start_with?("electrical-services-", "plumbing-") }
      .map { |category| category.fetch("slug") }

    assert_equal [ electrical.slug, plumbing.slug ], test_slugs
  end

  test "includes active subcategories under their parent" do
    parent = create_category(
      name: "Test Electrical services",
      slug: unique_slug("electrical-services")
    )
    child = create_category(
      name: "Test Electrical installations",
      slug: unique_slug("electrical-installations"),
      parent: parent
    )
    create_category(
      name: "Test Inactive electrical service",
      slug: unique_slug("inactive-electrical-service"),
      parent: parent,
      active: false
    )

    get "/api/v1/marketplace/service_categories", as: :json

    assert_response :success

    category = response.parsed_body.find do |item|
      item.fetch("slug") == parent.slug
    end

    assert_not_nil category
    assert_equal [ child.slug ],
      category.fetch("subcategories").map { |subcategory| subcategory.fetch("slug") }
  end

  private

  def unique_slug(base)
    "#{base}-#{SecureRandom.hex(4)}"
  end

  def create_category(name:, slug:, position: 0, parent: nil, active: true)
    ServiceCategory.create!(
      name: name,
      slug: slug,
      position: position,
      parent: parent,
      active: active
    )
  end
end
