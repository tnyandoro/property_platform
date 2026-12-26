module Api
  module V1
    module Marketplace
      class VendorsController < Api::V1::ApplicationController
        skip_before_action :authenticate_user!
        skip_before_action :require_management_workspace!

        DEFAULT_PER_PAGE = 20
        MAX_PER_PAGE = 50

        def index
          vendors = VendorBusiness.active
          vendors = filter_by_query(vendors)
          vendors = filter_by_category(vendors)
          vendors = filter_by_service_area(vendors)

          total_count = vendors.distinct.count(:id)
          page = positive_integer_param(:page, default: 1)
          per_page = positive_integer_param(:per_page, default: DEFAULT_PER_PAGE, maximum: MAX_PER_PAGE)

          vendors = vendors.distinct
                           .includes(:country, :service_categories, vendor_service_areas: :country)
                           .order(:business_name, :id)
                           .limit(per_page)
                           .offset((page - 1) * per_page)

          render json: {
            data: vendors.map { |vendor| serialize_vendor(vendor) },
            meta: {
              page: page,
              per_page: per_page,
              total_count: total_count,
              total_pages: (total_count.to_f / per_page).ceil
            }
          }
        end

        private

        def filter_by_query(scope)
          query = params[:q].to_s.strip
          return scope if query.blank?

          pattern = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
          scope.where(
            "vendor_businesses.business_name ILIKE :pattern OR vendor_businesses.description ILIKE :pattern",
            pattern: pattern
          )
        end

        def filter_by_category(scope)
          slug = params[:category].to_s.strip
          return scope if slug.blank?

          category = ServiceCategory.active.find_by!(slug: slug)
          category_ids = [ category.id ] + category.subcategories.active.pluck(:id)

          scope.joins(:service_categories)
               .where(service_categories: { id: category_ids })
        end

        def filter_by_service_area(scope)
          country_code = params[:country].to_s.strip
          location_filters = %i[region city suburb postal_code].select do |key|
            params[key].present?
          end
          return scope if country_code.blank? && location_filters.empty?

          areas = VendorServiceArea.all
          if country_code.present?
            country = Country.active.find_by!(iso_code: country_code.upcase)
            areas = areas.where(country_id: country.id)
          end

          location_filters.each do |key|
            column = VendorServiceArea.arel_table[key]
            areas = areas.where(Arel::Nodes::NamedFunction.new("LOWER", [ column ]).eq(params[key].to_s.strip.downcase))
          end

          scope.joins(:vendor_service_areas)
               .where(vendor_service_areas: { id: areas.select(:id) })
        end

        def positive_integer_param(key, default:, maximum: nil)
          value = params[key].presence
          number = value ? Integer(value.to_s, 10) : default
          raise ActionController::BadRequest, "#{key} must be a positive integer" unless number.positive?

          maximum ? [ number, maximum ].min : number
        rescue ArgumentError, TypeError
          raise ActionController::BadRequest, "#{key} must be a positive integer"
        end

        def serialize_vendor(vendor)
          {
            id: vendor.id,
            name: vendor.business_name,
            slug: vendor.slug,
            description: vendor.description,
            business_type: vendor.business_type,
            website_url: vendor.website_url,
            country: {
              iso_code: vendor.country.iso_code,
              name: vendor.country.name
            },
            service_categories: vendor.service_categories
                                     .select(&:active?)
                                     .sort_by { |category| [ category.position, category.name ] }
                                     .map { |category| { id: category.id, name: category.name, slug: category.slug } },
            service_areas: vendor.vendor_service_areas.map do |area|
              {
                country: {
                  iso_code: area.country.iso_code,
                  name: area.country.name
                },
                region: area.region,
                city: area.city,
                suburb: area.suburb,
                postal_code: area.postal_code,
                coverage_radius_km: area.coverage_radius_km
              }
            end
          }
        end
      end
    end
  end
end
