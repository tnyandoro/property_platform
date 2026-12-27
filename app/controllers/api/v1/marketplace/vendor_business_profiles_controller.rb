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

          ActiveRecord::Base.transaction do
            @vendor_business.update!(profile_params)
            update_service_categories! if params[:service_category_ids].present? || params.key?(:service_category_ids)
            replace_service_areas! if params[:service_areas].present? || params.key?(:service_areas)
          end

          render json: { data: serialize_profile }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages.presence || [ error.message ] },
            status: :unprocessable_entity
        rescue ArgumentError
          render json: { errors: [ "Service categories and service areas must be valid." ] },
            status: :unprocessable_entity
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

        def update_service_categories!
          category_ids = Array(params[:service_category_ids]).map(&:to_s).uniq
          categories = ServiceCategory.active.where(id: category_ids)
          unless categories.size == category_ids.size
            raise ActiveRecord::RecordInvalid.new(@vendor_business.tap do |business|
              business.errors.add(:service_categories, "include an unavailable category")
            end)
          end

          @vendor_business.service_categories = categories
        end

        def replace_service_areas!
          areas = params[:service_areas]
          unless areas.is_a?(Array) && areas.size <= 30
            raise ActiveRecord::RecordInvalid.new(@vendor_business.tap do |business|
              business.errors.add(:service_areas, "must contain no more than 30 locations")
            end)
          end

          attributes = areas.map do |area|
            values = area.permit(:region, :city, :suburb, :postal_code, :coverage_radius_km).to_h
            if values.values_at("city", "suburb", "postal_code").all?(&:blank?)
              raise ActiveRecord::RecordInvalid.new(@vendor_business.tap do |business|
                business.errors.add(:service_areas, "must include a city, suburb, or postal code")
              end)
            end
            values.merge("country_id" => @vendor_business.country_id)
          end

          @vendor_business.vendor_service_areas.destroy_all
          attributes.each { |values| @vendor_business.vendor_service_areas.create!(values) }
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
            service_categories: @vendor_business.service_categories.active.ordered.map do |category|
              { id: category.id, name: category.name, slug: category.slug }
            end,
            service_areas: @vendor_business.vendor_service_areas.includes(:country).order(:created_at).map do |area|
              {
                id: area.id, country_id: area.country_id, country_name: area.country.name,
                region: area.region, city: area.city, suburb: area.suburb,
                postal_code: area.postal_code, coverage_radius_km: area.coverage_radius_km
              }
            end,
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
