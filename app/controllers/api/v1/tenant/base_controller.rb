module Api
  module V1
    module Tenant
      class BaseController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :require_tenant_workspace!
        before_action :set_tenant_profile

        private

        def set_tenant_profile
          profiles = TenantProfile.joins(:party_account)
            .where(
              organization_id: current_organization.id,
              party_accounts: {
                organization_id: current_organization.id,
                user_id: current_user.id,
                status: "verified"
              }
            )
            .limit(2)
            .to_a

          @tenant_profile = profiles.one? ? profiles.first : nil
          render_not_found unless @tenant_profile
        end

        def eligible_leases
          Lease.joins(:property, :unit)
            .where(
              organization_id: current_organization.id,
              tenant_id: @tenant_profile.party_id,
              status: "active",
              properties: { organization_id: current_organization.id },
              units: { organization_id: current_organization.id }
            )
            .where("start_date <= ? AND (end_date IS NULL OR end_date >= ?)", Date.current, Date.current)
        end
      end
    end
  end
end
