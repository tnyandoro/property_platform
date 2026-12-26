module Api
  module V1
    module Marketplace
      class VendorBusinessProfilesController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_vendor_membership

        def show
          return render_forbidden unless manager?

          render json: { data: serialize_profile }
        end

        def update
          return render_forbidden unless manager?

          if @vendor_business.update(profile_params)
            render json: { data: serialize_profile }
          else
            render json: { errors: @vendor_business.errors.full_messages }, status: :unprocessable_entity
          end
        end

        private

        def set_vendor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @vendor_membership = current_user.vendor_memberships.active
            .includes(:vendor_business).find_by(vendor_business_id: params[:vendor_business_id])
          return render_forbidden unless @vendor_membership

          @vendor_business = @vendor_membership.vendor_business
        end

        def manager?
          %w[owner manager].include?(@vendor_membership.role)
        end

        def profile_params
          params.require(:vendor_business).permit(
            :business_name, :legal_name, :description, :contact_email, :contact_phone, :website_url
          )
        end

        def serialize_profile
          {
            id: @vendor_business.id,
            business_name: @vendor_business.business_name,
            legal_name: @vendor_business.legal_name,
            slug: @vendor_business.slug,
            description: @vendor_business.description,
            business_type: @vendor_business.business_type,
            contact_email: @vendor_business.contact_email,
            contact_phone: @vendor_business.contact_phone,
            website_url: @vendor_business.website_url,
            status: @vendor_business.status,
            country: {
              id: @vendor_business.country_id,
              iso_code: @vendor_business.country.iso_code,
              name: @vendor_business.country.name
            }
          }
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end
      end
    end
  end
end
