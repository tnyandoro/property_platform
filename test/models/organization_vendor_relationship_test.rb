require "test_helper"

class OrganizationVendorRelationshipTest < ActiveSupport::TestCase
  setup do
    currency = Currency.create!(code: "TST", name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: "XT",
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )
    @country = country
    @organization = Organization.create!(name: "Relationship Org #{SecureRandom.hex(4)}")
    @creator = create_user("creator")
    @vendor_business = create_vendor_business("primary")
  end

  test "creates a pending relationship between an organisation and vendor" do
    relationship = @organization.organization_vendor_relationships.create!(
      vendor_business: @vendor_business,
      created_by: @creator
    )

    assert relationship.pending?
    assert_equal @organization, relationship.organization
    assert_equal @vendor_business, relationship.vendor_business
    assert_equal @creator, relationship.created_by
    assert_nil relationship.activated_at
  end

  test "allows one vendor to work with multiple organisations" do
    second_organization = Organization.create!(name: "Second relationship org #{SecureRandom.hex(4)}")

    @organization.organization_vendor_relationships.create!(
      vendor_business: @vendor_business,
      created_by: @creator
    )
    second_organization.organization_vendor_relationships.create!(
      vendor_business: @vendor_business,
      created_by: @creator
    )

    assert_equal 2, @vendor_business.organization_vendor_relationships.count
  end

  test "prevents duplicate relationships for the same organisation and vendor" do
    @organization.organization_vendor_relationships.create!(
      vendor_business: @vendor_business,
      created_by: @creator
    )

    duplicate = @organization.organization_vendor_relationships.new(
      vendor_business: @vendor_business,
      created_by: @creator
    )

    assert_not duplicate.valid?
    assert duplicate.errors[:vendor_business_id].any?
  end

  test "allows different vendors to be linked to the same organisation" do
    @organization.organization_vendor_relationships.create!(
      vendor_business: @vendor_business,
      created_by: @creator
    )
    second_vendor = create_vendor_business("second")
    @organization.organization_vendor_relationships.create!(
      vendor_business: second_vendor,
      created_by: @creator
    )

    assert_equal 2, @organization.organization_vendor_relationships.count
  end

  test "validates lifecycle status and activation metadata" do
    relationship = @organization.organization_vendor_relationships.new(
      vendor_business: @vendor_business,
      created_by: @creator,
      status: "active"
    )

    assert_not relationship.valid?
    assert relationship.errors[:activated_at].any?

    relationship.activated_at = Time.current
    assert relationship.valid?
  end

  test "requires termination metadata only for terminated relationships" do
    relationship = @organization.organization_vendor_relationships.new(
      vendor_business: @vendor_business,
      created_by: @creator,
      status: "terminated",
      activated_at: Time.current
    )

    assert_not relationship.valid?
    assert relationship.errors[:terminated_at].any?

    relationship.terminated_at = Time.current
    assert relationship.valid?
  end

  test "rejects unsupported statuses" do
    relationship = @organization.organization_vendor_relationships.new(
      vendor_business: @vendor_business,
      created_by: @creator,
      status: "approved"
    )

    assert_not relationship.valid?
    assert relationship.errors[:status].any?
  end

  test "database rejects unsupported statuses" do
    assert_raises(ActiveRecord::StatementInvalid) do
      OrganizationVendorRelationship.insert_all!([ {
        id: SecureRandom.uuid,
        organization_id: @organization.id,
        vendor_business_id: @vendor_business.id,
        created_by_id: @creator.id,
        status: "approved",
        created_at: Time.current,
        updated_at: Time.current
      } ])
    end
  end

  private

  def create_user(prefix)
    User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize,
      last_name: "Tester",
      password: "password123",
      skip_initial_organization_membership: true
    )
  end

  def create_vendor_business(prefix)
    VendorBusiness.create!(
      business_name: "#{prefix.capitalize} Relationship Services #{SecureRandom.hex(3)}",
      slug: "#{prefix}-relationship-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: @country,
      contact_email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789"
    )
  end
end
