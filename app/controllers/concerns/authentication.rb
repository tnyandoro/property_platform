module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_user!
  end

  private

  def current_user
    Current.user
  end

  def current_organization
    Current.organization
  end

  def authenticate_user!
    payload = verified_token
    return authentication_required unless payload
    return authentication_required if token_revoked?(payload)

    user_id = token_value(payload, "user_id")
    user = User.find_by(id: user_id)
    return authentication_required unless user
    return authentication_required if token_issued_before_password_change?(payload, user)

    workspace = token_value(payload, "workspace").presence || "management"
    organization_id = token_value(payload, "organization_id")

    case workspace
    when "management"
      membership = resolve_management_membership(
        user,
        organization_id,
        token_value(payload, "membership_id")
      )
      return authentication_required unless membership
      return email_verification_required unless user.email_verified_at.present?

      Current.user = user
      Current.organization = membership.organization
      Current.membership = membership
      Current.workspace = "management"
    when "tenant"
      organization = resolve_tenant_organization(user, organization_id)
      return authentication_required unless organization && tenant_account?(user, organization)

      Current.user = user
      Current.organization = organization
      Current.membership = nil
      Current.workspace = "tenant"
    when "owner"
      organization = resolve_owner_organization(user, organization_id)
      return authentication_required unless organization && owner_account?(user, organization)

      Current.user = user
      Current.organization = organization
      Current.membership = nil
      Current.workspace = "owner"
    when "vendor"
      membership = user.vendor_memberships.active.includes(:vendor_business).find_by(
        id: token_value(payload, "vendor_membership_id"),
        vendor_business_id: token_value(payload, "vendor_business_id")
      )
      return authentication_required unless membership
      # Closed, suspended, and rejected businesses cannot use vendor workspace tokens.
      return authentication_required unless %w[pending verified].include?(membership.vendor_business.status)
      return email_verification_required unless user.email_verified_at.present?

      Current.user = user
      Current.organization = nil
      Current.membership = membership
      Current.workspace = "vendor"
    else
      authentication_required
    end
  end

  def issue_token(user, organization:, workspace:, membership: nil)
    issued_at = Time.current
    expires_at = issued_at + 24.hours

    payload = {
      token_id: SecureRandom.uuid,
      issued_at: issued_at.to_f,
      expires_at: expires_at.to_i,
      user_id: user.id,
      organization_id: organization.id,
      workspace: workspace
    }

    payload[:membership_id] = membership.id if membership

    Rails.application.message_verifier(:authentication).generate(
      payload,
      purpose: :access_token,
      expires_at: expires_at
    )
  end

  def issue_vendor_token(user, membership)
    issued_at = Time.current
    expires_at = issued_at + 24.hours
    payload = {
      token_id: SecureRandom.uuid,
      issued_at: issued_at.to_f,
      expires_at: expires_at.to_i,
      user_id: user.id,
      workspace: "vendor",
      vendor_business_id: membership.vendor_business_id,
      vendor_membership_id: membership.id
    }

    Rails.application.message_verifier(:authentication).generate(
      payload,
      purpose: :access_token,
      expires_at: expires_at
    )
  end

  def require_management_workspace!
    return if Current.workspace == "management"

    render json: { error: "Management workspace required" }, status: :forbidden
  end

  def require_tenant_workspace!
    return if Current.workspace == "tenant"

    render json: { error: "Tenant workspace required" }, status: :forbidden
  end

  def require_owner_workspace!
    return if Current.workspace == "owner"

    render json: { error: "Owner workspace required" }, status: :forbidden
  end

  def verified_token
    token = request.headers["Authorization"].to_s.delete_prefix("Bearer ").presence
    return if token.blank?

    Rails.application.message_verifier(:authentication).verified(
      token,
      purpose: :access_token
    )
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    nil
  end

  def token_revoked?(payload)
    token_id = token_value(payload, "token_id")
    return true if token_id.blank?

    AccessTokenRevocation.active.exists?(token_id: token_id)
  end

  def token_value(payload, key)
    return unless payload

    payload[key] || payload[key.to_sym]
  end

  def token_issued_before_password_change?(payload, user)
    changed_at = user.password_changed_at
    return false unless changed_at

    issued_at = token_value(payload, "issued_at")

    # Existing 24-hour tokens predate issued_at; infer their issue time.
    if issued_at.blank?
      expires_at = token_value(payload, "expires_at")
      return true if expires_at.blank?

      issued_at = expires_at.to_i - 24.hours.to_i
    end

    issued_at.to_f <= changed_at.to_f
  end


  def resolve_management_membership(user, organization_id, membership_id)
    membership = if organization_id.present?
      user.membership_for(organization_id)
    else
      memberships = user.organization_memberships.active.order(:created_at, :id).limit(2).to_a
      memberships.one? ? memberships.first : nil
    end

    return unless membership
    return if membership_id.present? && membership.id.to_s != membership_id.to_s

    membership
  end

  def resolve_tenant_organization(user, organization_id)
    return Organization.find_by(id: organization_id) if organization_id.present?

    organization_ids = eligible_tenant_profiles(user).map(&:organization_id).uniq
    return unless organization_ids.one?

    Organization.find_by(id: organization_ids.first)
  end

  def tenant_account?(user, organization)
    return false unless user.email_verified_at.present?

    eligible_tenant_profiles(user, organization).any?
  end

  def eligible_tenant_profiles(user, organization = nil)
    profiles = TenantProfile.joins(:party_account)
      .where(
        party_accounts: {
          user_id: user.id,
          status: "verified"
        }
      )
    profiles = profiles.where(organization_id: organization.id) if organization

    profiles.select do |profile|
      Lease.where(
        organization_id: profile.organization_id,
        tenant_id: profile.party_id,
        status: "active"
      ).where(
        "start_date <= ? AND (end_date IS NULL OR end_date >= ?)",
        Date.current,
        Date.current
      ).exists?
    end
  end

  def resolve_owner_organization(user, organization_id)
    if organization_id.present?
      organization = Organization.find_by(id: organization_id)
      return organization if organization && owner_account?(user, organization)

      return
    end

    organization_ids = eligible_owner_ownerships(user).distinct.pluck("property_ownerships.organization_id")
    return unless organization_ids.one?

    Organization.find_by(id: organization_ids.first)
  end

  def owner_account?(user, organization)
    return false unless user.email_verified_at.present?

    eligible_owner_ownerships(user, organization).exists?
  end

  def eligible_owner_ownerships(user, organization = nil)
    ownerships = PropertyOwnership.joins(:party)
      .joins(
        "INNER JOIN party_accounts ON party_accounts.party_id = property_ownerships.party_id " \
        "AND party_accounts.organization_id = property_ownerships.organization_id"
      )
      .where(
        property_ownerships: { verification_status: "verified" },
        party_accounts: { user_id: user.id, status: "verified" }
      )
      .merge(PropertyOwnership.active_on(Date.current))
    ownerships = ownerships.where(property_ownerships: { organization_id: organization.id }) if organization

    ownerships
  end

  def email_verification_required
    render json: {
      error: "Please verify your email address before accessing your account.",
      code: "email_verification_required"
    }, status: :forbidden
  end

  def authentication_required
    render json: { error: "Authentication required" }, status: :unauthorized
  end
end
