require "test_helper"

class UnitSubscriptionLimitTest < ActiveSupport::TestCase
  test "enforces the plan limit for new billable units" do
    organization = Organization.create!(name: "Unit limit organisation")
    OrganizationSubscription.start_trial!(organization: organization, plan_code: "starter")
    property = Property.create!(organization: organization, name: "Limit property", property_type: "residential")
    building = Building.create!(organization: organization, property: property, name: "Block A")

    5.times do |index|
      assert build_unit(organization, property, building, "A#{index + 1}").save
    end

    rejected_unit = build_unit(organization, property, building, "A6")
    assert_not rejected_unit.save
    assert_includes rejected_unit.errors.full_messages.join(" "), "reached its starter plan unit limit"
    assert_equal 5, organization.units.where(status: Unit::BILLABLE_STATUSES).count
  end

  test "inactive units do not consume capacity and can be created after trial expiry" do
    organization = Organization.create!(name: "Inactive unit limit organisation")
    subscription = OrganizationSubscription.start_trial!(organization: organization, plan_code: "starter")
    subscription.update!(trial_started_at: 2.minutes.ago, trial_ends_at: 1.minute.ago, status: "expired")
    property = Property.create!(organization: organization, name: "Inactive property", property_type: "residential")
    building = Building.create!(organization: organization, property: property, name: "Block B")

    inactive_unit = build_unit(organization, property, building, "B1", status: "inactive")
    assert inactive_unit.save
  end

  test "inactive units cannot be reactivated over the limit" do
    organization = Organization.create!(name: "Reactivation unit limit organisation")
    OrganizationSubscription.start_trial!(organization: organization, plan_code: "starter")
    property = Property.create!(organization: organization, name: "Reactivation property", property_type: "residential")
    building = Building.create!(organization: organization, property: property, name: "Block C")

    5.times do |index|
      assert build_unit(organization, property, building, "C#{index + 1}").save
    end

    inactive_unit = build_unit(organization, property, building, "C6", status: "inactive")
    assert inactive_unit.save
    inactive_unit.status = "active"

    assert_not inactive_unit.save
    assert_includes inactive_unit.errors.full_messages.join(" "), "reached its starter plan unit limit"
  end

  test "expired subscriptions cannot add billable units" do
    organization = Organization.create!(name: "Expired unit limit organisation")
    subscription = OrganizationSubscription.start_trial!(organization: organization, plan_code: "starter")
    subscription.update!(trial_started_at: 2.minutes.ago, trial_ends_at: 1.minute.ago, status: "expired")
    property = Property.create!(organization: organization, name: "Expired property", property_type: "residential")
    building = Building.create!(organization: organization, property: property, name: "Block D")

    unit = build_unit(organization, property, building, "D1")
    assert_not unit.save
    assert_includes unit.errors.full_messages.join(" "), "subscription does not allow new units"
  end

  private

  def build_unit(organization, property, building, number, status: "active")
    Unit.new(
      organization: organization,
      property: property,
      building: building,
      unit_number: number,
      status: status,
      bedrooms: 1,
      bathrooms: 1
    )
  end
end
