
require "test_helper"

class ServiceCategoryTest < ActiveSupport::TestCase
  test "creates a top-level service category" do
    category = create_category("Electrical services")

    assert_nil category.parent
    assert category.active?
  end

  test "supports nested service categories" do
    parent = create_category("Electrical services")
    child = create_category("Electrical installations", parent: parent)

    assert_equal parent, child.parent
    assert_includes parent.subcategories, child
  end

  test "rejects duplicate slugs" do
    slug = unique_slug("plumbing")

    create_category("Plumbing", slug: slug)

    duplicate = ServiceCategory.new(
      name: "Plumbing services",
      slug: slug
    )

    assert_not duplicate.valid?
    assert duplicate.errors[:slug].any?
  end

  test "rejects invalid slugs" do
    category = ServiceCategory.new(
      name: "Invalid category",
      slug: "Invalid Category!"
    )

    assert_not category.valid?
    assert category.errors[:slug].any?
  end

  test "rejects negative positions" do
    category = ServiceCategory.new(
      name: "Plumbing",
      slug: unique_slug("plumbing"),
      position: -1
    )

    assert_not category.valid?
    assert category.errors[:position].any?
  end

  test "rejects a category as its own parent" do
    category = create_category("Plumbing")
    category.parent = category

    assert_not category.valid?
    assert category.errors[:parent].any?
  end

  test "rejects circular category hierarchies" do
    parent = create_category("Electrical services")
    child = create_category("Electrical installations", parent: parent)

    parent.parent = child

    assert_not parent.valid?
    assert parent.errors[:parent].any?
  end

  test "orders active categories by position and name" do
    second = create_category("Plumbing", position: 2)
    first = create_category("Electrical services", position: 1)

    create_category("Inactive category", position: 0, active: false)

    ordered = ServiceCategory.active.ordered.where(id: [first.id, second.id])

    assert_equal [first, second], ordered.to_a
  end

  private

  def unique_slug(base)
    "#{base}-#{SecureRandom.hex(4)}"
  end

  def create_category(name, slug: nil, position: 0, parent: nil, active: true)
    ServiceCategory.create!(
      name: name,
      slug: slug || unique_slug(name.parameterize),
      position: position,
      parent: parent,
      active: active
    )
  end
end
