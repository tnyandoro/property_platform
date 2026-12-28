require "test_helper"

class VendorMembershipTest < ActiveSupport::TestCase
  setup do
    currency = Currency.create!(
      code: "TST",
      name: "Test Currency",
      symbol: "T"
    )
    country = Country.create!(
      iso_code: "XT",
      name: "Test Country",
      phone_calling_code: "+999",
      default_currency: currency
    )

    @vendor_business = VendorBusiness.create!(
      business_name: "Membership Test Services",
      slug: "membership-test-#{SecureRandom.hex(4)}",
      business_type: "sole_trader",
      country: country,
      contact_email: "contact-#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789"
    )

    @owner = create_user("owner")
    @manager = create_user("manager")
    @staff = create_user("staff")
  end

  test "creates an active owner membership" do
    membership = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )

    assert membership.owner?
    assert_equal @vendor_business, membership.vendor_business
    assert_includes @owner.vendor_businesses, @vendor_business
  end

  test "allows multiple owners for the same vendor business" do
    first_owner = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )
    second_owner = @vendor_business.vendor_memberships.create!(
      user: @manager,
      role: "owner"
    )

    assert first_owner.owner?
    assert second_owner.owner?
    assert_equal 2, @vendor_business.vendor_memberships.active.owners.count
  end

  test "requires the first membership to be an active owner" do
    membership = @vendor_business.vendor_memberships.new(
      user: @staff,
      role: "staff",
      status: "active"
    )

    assert_not membership.valid?
    assert_includes membership.errors[:base],
                    "The vendor business must retain at least one active owner"
  end

  test "allows managers and staff after an active owner exists" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    manager = @vendor_business.vendor_memberships.create!(
      user: @manager,
      role: "manager"
    )
    staff = @vendor_business.vendor_memberships.create!(
      user: @staff,
      role: "staff"
    )

    assert manager.manager?
    assert staff.staff?
  end

  test "rejects unsupported roles and statuses" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    membership = @vendor_business.vendor_memberships.new(
      user: @manager,
      role: "administrator",
      status: "pending"
    )

    assert_not membership.valid?
    assert membership.errors[:role].any?
    assert membership.errors[:status].any?
  end

  test "prevents duplicate memberships for the same user and vendor business" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    duplicate = @vendor_business.vendor_memberships.new(
      user: @owner,
      role: "staff"
    )

    assert_not duplicate.valid?
    assert duplicate.errors[:user_id].any?
  end

  test "allows the same user to belong to multiple vendor businesses" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")
    second_business = create_vendor_business

    second_business.vendor_memberships.create!(user: @owner, role: "owner")

    assert_equal 2, @owner.vendor_memberships.active.count
    assert_equal 2, @owner.vendor_businesses.count
  end

  test "prevents suspending the last active owner" do
    membership = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )

    assert_not membership.update(status: "suspended")
    assert membership.errors[:base].any?
    assert membership.reload.owner?
  end

  test "prevents changing the last active owner to manager or staff" do
    membership = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )

    assert_not membership.update(role: "manager")
    assert membership.errors[:base].any?
    assert membership.reload.owner?
  end

  test "allows suspending an owner when another active owner remains" do
    membership = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )
    @vendor_business.vendor_memberships.create!(
      user: @manager,
      role: "owner"
    )

    assert membership.update(status: "suspended")
    assert_equal "suspended", membership.status
  end

  test "allows revoking an owner when another active owner remains" do
    membership = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )
    @vendor_business.vendor_memberships.create!(
      user: @manager,
      role: "owner"
    )

    assert membership.update(status: "revoked")
    assert_equal "revoked", membership.status
  end

  test "does not allow membership records to be deleted" do
    membership = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )

    assert_not membership.destroy
    assert VendorMembership.exists?(membership.id)
  end

  test "allows changing an owner to manager when another active owner remains" do
    membership = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )
    @vendor_business.vendor_memberships.create!(
      user: @manager,
      role: "owner"
    )

    assert membership.update(role: "manager")
    assert membership.manager?
  end

  test "records the user who added a membership" do
    @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )

    membership = VendorMemberships::Manage.create!(
      vendor_business: @vendor_business,
      actor: @owner,
      attributes: { user: @manager, role: "owner" }
    )

    assert_equal @owner, membership.added_by
  end

  test "managed membership changes preserve at least one active owner" do
    first_owner = @vendor_business.vendor_memberships.create!(
      user: @owner,
      role: "owner"
    )
    second_owner = @vendor_business.vendor_memberships.create!(
      user: @manager,
      role: "owner"
    )

    VendorMemberships::Manage.update!(
      membership: first_owner,
      attributes: { status: "suspended" }
    )

    assert_raises(ActiveRecord::RecordInvalid) do
      VendorMemberships::Manage.update!(
        membership: second_owner,
        attributes: { status: "suspended" }
      )
    end

    assert_equal "suspended", first_owner.reload.status
    assert second_owner.reload.owner?
    assert_equal 1, @vendor_business.vendor_memberships.active.owners.count
  end

  test "database rejects unsupported roles" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    assert_raises(ActiveRecord::StatementInvalid) do
      VendorMembership.insert_all!([ {
        id: SecureRandom.uuid,
        vendor_business_id: @vendor_business.id,
        user_id: @staff.id,
        role: "administrator",
        status: "active",
        created_at: Time.current,
        updated_at: Time.current
      } ])
    end
  end

  test "database rejects unsupported statuses" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    assert_raises(ActiveRecord::StatementInvalid) do
      VendorMembership.insert_all!([ {
        id: SecureRandom.uuid,
        vendor_business_id: @vendor_business.id,
        user_id: @staff.id,
        role: "staff",
        status: "pending",
        created_at: Time.current,
        updated_at: Time.current
      } ])
    end
  end

  test "adds a new membership through the management service" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    membership = VendorMemberships::Manage.add_or_reactivate!(
      vendor_business: @vendor_business,
      actor: @owner,
      attributes: { user: @staff, role: "staff" }
    )

    assert membership.persisted?
    assert membership.active?
    assert_equal "staff", membership.role
    assert_equal @owner, membership.added_by
  end

  test "reactivates an existing inactive membership" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    membership = @vendor_business.vendor_memberships.create!(
      user: @staff, role: "staff", status: "revoked"
    )

    result = VendorMemberships::Manage.add_or_reactivate!(
      vendor_business: @vendor_business,
      actor: @owner,
      attributes: { user: @staff, role: "manager" }
    )

    assert_equal membership.id, result.id
    assert result.active?
    assert_equal "manager", result.role
    assert_equal @owner, result.added_by
    assert_equal 1, @vendor_business.vendor_memberships.where(user: @staff).count
  end

  test "rejects adding a user who already has active membership" do
    @vendor_business.vendor_memberships.create!(user: @owner, role: "owner")

    existing = @vendor_business.vendor_memberships.create!(
      user: @staff, role: "staff"
    )

    error = assert_raises(ActiveRecord::RecordInvalid) do
      VendorMemberships::Manage.add_or_reactivate!(
        vendor_business: @vendor_business,
        actor: @owner,
        attributes: { user: @staff, role: "manager" }
      )
    end

    assert_includes error.record.errors.full_messages,
                    "This account already has active access."
    assert_equal "staff", existing.reload.role
  end

  test "rejects adding a member when the actor was demoted after loading membership" do
    actor_membership = @vendor_business.vendor_memberships.create!(
      user: @owner, role: "owner"
    )
    @vendor_business.vendor_memberships.create!(
      user: @manager, role: "owner"
    )

    stale_actor_membership = VendorMembership.find(actor_membership.id)
    actor_membership.update!(role: "manager")

    assert_raises(VendorMemberships::Manage::ForbiddenError) do
      VendorMemberships::Manage.add_or_reactivate!(
        vendor_business: @vendor_business,
        actor: @owner,
        attributes: { user: @staff, role: "staff" },
        required_role: :owner
      )
    end

    assert_equal "owner", stale_actor_membership.role
    assert_not @vendor_business.vendor_memberships.exists?(user: @staff)
  end

  test "rejects changing a role when the actor was demoted after loading membership" do
    actor_membership = @vendor_business.vendor_memberships.create!(
      user: @owner, role: "owner"
    )
    @vendor_business.vendor_memberships.create!(
      user: @manager, role: "owner"
    )
    target = @vendor_business.vendor_memberships.create!(
      user: @staff, role: "staff"
    )

    stale_actor_membership = VendorMembership.find(actor_membership.id)
    actor_membership.update!(role: "manager")

    assert_raises(VendorMemberships::Manage::ForbiddenError) do
      VendorMemberships::Manage.update!(
        membership: target,
        actor: @owner,
        required_role: :owner,
        attributes: { role: "manager" }
      )
    end

    assert_equal "owner", stale_actor_membership.role
    assert_equal "staff", target.reload.role
  end

  test "rejects revoking access when the actor was demoted after loading membership" do
    @vendor_business.vendor_memberships.create!(
      user: @owner, role: "owner"
    )
    actor_membership = @vendor_business.vendor_memberships.create!(
      user: @manager, role: "manager"
    )
    target = @vendor_business.vendor_memberships.create!(
      user: @staff, role: "staff"
    )

    stale_actor_membership = VendorMembership.find(actor_membership.id)
    actor_membership.update!(role: "staff")

    assert_raises(VendorMemberships::Manage::ForbiddenError) do
      VendorMemberships::Manage.revoke!(
        membership: target,
        actor: @manager,
        required_role: :manager
      )
    end

    assert_equal "manager", stale_actor_membership.role
    assert_equal "active", target.reload.status
  end

  private

  def create_user(prefix)
    User.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize,
      last_name: "Tester",
      password: "password123"
    )
  end

  def create_vendor_business
    VendorBusiness.create!(
      business_name: "Second Vendor #{SecureRandom.hex(3)}",
      slug: "second-vendor-#{SecureRandom.hex(4)}",
      business_type: "informal",
      country: @vendor_business.country,
      contact_email: "second-#{SecureRandom.hex(4)}@example.com",
      contact_phone: "+27123456789"
    )
  end
end
