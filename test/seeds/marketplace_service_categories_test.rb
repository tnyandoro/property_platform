require "test_helper"
require_relative "../../db/seeds/marketplace_service_categories"

class MarketplaceServiceCategoriesSeederTest < ActiveSupport::TestCase
  test "seeds all eleven platform-wide service categories" do
    Marketplace::ServiceCategorySeeder.call

    assert_equal 11, ServiceCategory.count
    assert_equal 11, ServiceCategory.top_level.count
    assert_equal 11, ServiceCategory.active.count
  end

  test "seeds categories in the configured order" do
    Marketplace::ServiceCategorySeeder.call

    categories = ServiceCategory.ordered.to_a

    assert_equal(
      Marketplace::ServiceCategorySeeder::CATEGORIES.map { |category| category[:slug] },
      categories.map(&:slug)
    )

    assert_equal (1..11).to_a, categories.map(&:position)
  end

  test "seeding is idempotent" do
    Marketplace::ServiceCategorySeeder.call
    Marketplace::ServiceCategorySeeder.call

    assert_equal 11, ServiceCategory.count
  end

  test "rejects existing categories with conflicting attributes" do
    category = ServiceCategory.find_by!(slug: "electrical-services")

    category.update!(
      name: "Incorrect name",
      description: "Incorrect description"
    )

    error = assert_raises(RuntimeError) do
      Marketplace::ServiceCategorySeeder.call
    end

    assert_includes error.message, "electrical-services"
    assert_includes error.message, "name"
  end
end