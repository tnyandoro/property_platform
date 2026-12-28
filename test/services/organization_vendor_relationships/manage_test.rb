require "test_helper"

class OrganizationVendorRelationships::ManageTest < ActiveSupport::TestCase
  setup do
    currency = Currency.create!(code: "TST", name: "Test Currency", symbol: "$")
    country = Country.create!(
      iso_code: "XT",
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )

    @organization = Organization.create!(name: "Manage Org #{SecureRandom.hex(4)}")
    @creator = create_user("creator")
    @vendor_business = create_vendor_business(country)
  end

  test "creates a pending relationship without granting vendor membership" do
    relationship = OrganizationVendorRelationships::Manage.create!(
      organization: @organization,
      vendor_business: @vendor_business,
      actor: @creator,
      notes: "Approved supplier"
    )

    assert relationship.pending?
    assert_equal @creator, relationship.created_by
    assert_equal "Approved supplier", relationship.notes
    assert_nil relationship.activated_at
    assert_equal 0, @vendor_business.vendor_memberships.count
  end

  test "activates a pending relationship and records activation time" do
    relationship = create_relationship

    result = OrganizationVendorRelationships::Manage.activate!(
      relationship: relationship
    )

    assert result.active?
    assert_not_nil result.activated_at
    assert_nil result.terminated_at
  end

  test "suspends and reactivates while preserving original activation time" do
    relationship = create_relationship
    OrganizationVendorRelationships::Manage.activate!(relationship: relationship)
    original_activation = relationship.reload.activated_at

    OrganizationVendorRelationships::Manage.suspend!(relationship: relationship)

    assert relationship.reload.suspended?
    assert_equal original_activation, relationship.activated_at

    OrganizationVendorRelationships::Manage.reactivate!(relationship: relationship)

    assert relationship.reload.active?
    assert_equal original_activation, relationship.activated_at
    assert_nil relationship.terminated_at
  end

  test "can terminate a pending relationship without an activation time" do
    relationship = create_relationship

    OrganizationVendorRelationships::Manage.terminate!(relationship: relationship)

    assert relationship.reload.terminated?
    assert_nil relationship.activated_at
    assert_not_nil relationship.terminated_at
  end

  test "can terminate an active relationship and retain its activation time" do
    relationship = create_relationship
    OrganizationVendorRelationships::Manage.activate!(relationship: relationship)
    original_activation = relationship.reload.activated_at

    OrganizationVendorRelationships::Manage.terminate!(relationship: relationship)

    assert relationship.reload.terminated?
    assert_equal original_activation, relationship.activated_at
    assert_not_nil relationship.terminated_at
  end

  test "allows a new relationship after the previous one was terminated" do
    first = create_relationship
    OrganizationVendorRelationships::Manage.terminate!(relationship: first)

    second = OrganizationVendorRelationships::Manage.create!(
      organization: @organization,
      vendor_business: @vendor_business,
      actor: @creator
    )

    assert second.pending?
    assert_not_equal first.id, second.id
    assert_equal 2, @organization.organization_vendor_relationships.count
  end

  test "rejects a second non-terminated relationship for the same pair" do
    create_relationship

    assert_raises(ActiveRecord::RecordInvalid) do
      OrganizationVendorRelationships::Manage.create!(
        organization: @organization,
        vendor_business: @vendor_business,
        actor: @creator
      )
    end
  end

  test "rejects transitions that are not allowed from the current state" do
    relationship = create_relationship

    assert_raises(OrganizationVendorRelationships::Manage::InvalidStateError) do
      OrganizationVendorRelationships::Manage.suspend!(relationship: relationship)
    end

    OrganizationVendorRelationships::Manage.activate!(relationship: relationship)

    assert_raises(OrganizationVendorRelationships::Manage::InvalidStateError) do
      OrganizationVendorRelationships::Manage.activate!(relationship: relationship)
    end

    OrganizationVendorRelationships::Manage.terminate!(relationship: relationship)

    assert_raises(OrganizationVendorRelationships::Manage::InvalidStateError) do
      OrganizationVendorRelationships::Manage.reactivate!(relationship: relationship)
    end
  end

  test "can terminate a suspended relationship" do
    relationship = create_relationship
    OrganizationVendorRelationships::Manage.activate!(relationship: relationship)
    original_activation = relationship.reload.activated_at
    OrganizationVendorRelationships::Manage.suspend!(relationship: relationship)

    OrganizationVendorRelationships::Manage.terminate!(relationship: relationship)

    assert relationship.reload.terminated?
    assert_equal original_activation, relationship.activated_at
    assert_not_nil relationship.terminated_at
  end

  test "reloads a stale relationship before checking its transition" do
    relationship = create_relationship
    stale_relationship = OrganizationVendorRelationship.find(relationship.id)

    OrganizationVendorRelationships::Manage.terminate!(relationship: relationship)

    assert stale_relationship.pending?

    assert_raises(OrganizationVendorRelationships::Manage::InvalidStateError) do
      OrganizationVendorRelationships::Manage.activate!(
        relationship: stale_relationship
      )
    end

    assert stale_relationship.reload.terminated?
    assert_nil stale_relationship.activated_at
  end

  private

  def create_relationship
    OrganizationVendorRelationships::Manage.create!(
      organization: @organization,
      vendor_business: @vendor_business,
      actor: @creator
    )
  end

  def create_user(prefix)
    User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize,
      last_name: "Tester",
      password: "password123",
      skip_initial_organization_membership: true
    )
  end

  def create_vendor_business(country)
    VendorBusiness.create!(
      business_name: "Test Vendor #{SecureRandom.hex(4)}",
      slug: "test-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "vendor-#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789"
    )
  end
end
