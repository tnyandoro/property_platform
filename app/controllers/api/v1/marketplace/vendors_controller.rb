module Api
  module V1
    module Marketplace
      class VendorsController < Api::V1::ApplicationController
        skip_before_action :authenticate_user!, only: %i[index show]
        skip_before_action :require_management_workspace!

        DEFAULT_PER_PAGE = 20
        MAX_PER_PAGE = 50
        MAX_DISTANCE_KM = 500

        def mine
          memberships = current_user.vendor_memberships.active
            .includes(vendor_business: [ :country, :service_categories ])
            .order(:created_at, :id)

          render json: {
            data: memberships.map do |membership|
              vendor = membership.vendor_business
              {
                id: vendor.id,
                name: vendor.business_name,
                slug: vendor.slug,
                status: vendor.status,
                role: membership.role,
                country: { iso_code: vendor.country.iso_code, name: vendor.country.name },
                currency: {
                  id: vendor.country.default_currency_id,
                  code: vendor.country.default_currency.code,
                  symbol: vendor.country.default_currency.symbol,
                  decimal_places: vendor.country.default_currency.decimal_places
                },
                service_categories: vendor.service_categories.active.order(:position, :name)
                  .map { |category| { id: category.id, name: category.name } }
              }
            end
          }
        end

        def show
          vendor = VendorBusiness.active
            .includes(:country, :service_categories, :vendor_reviews, vendor_service_areas: :country)
            .find_by!(slug: params[:id])

          render json: {
            data: serialize_vendor(vendor).merge(
              reviews: vendor.vendor_reviews.recent.limit(10).map do |review|
                {
                  id: review.id,
                  rating: review.rating,
                  comment: review.comment,
                  created_at: review.created_at
                }
              end
            )
          }
        end

        def index
          vendors = VendorBusiness.active
          vendors = filter_by_query(vendors)
          vendors = filter_by_category(vendors)
          vendors = filter_by_service_area(vendors)
          vendors = filter_by_distance(vendors)

          total_count = vendors.distinct.count(:id)
          page = positive_integer_param(:page, default: 1)
          per_page = positive_integer_param(:per_page, default: DEFAULT_PER_PAGE, maximum: MAX_PER_PAGE)

          vendors = apply_sort(vendors).distinct
                           .includes(:country, :service_categories, :vendor_reviews, vendor_service_areas: :country)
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

        def apply_sort(scope)
          case params[:sort].to_s
          when "", "name"
            scope.order(:business_name, :id)
          when "rating"
            scope.select("vendor_businesses.*, (SELECT AVG(vendor_reviews.rating) FROM vendor_reviews WHERE vendor_reviews.vendor_business_id = vendor_businesses.id) AS marketplace_rating")
              .order(Arel.sql("marketplace_rating DESC NULLS LAST, vendor_businesses.business_name ASC, vendor_businesses.id ASC"))
          when "reviews"
            scope.select("vendor_businesses.*, (SELECT COUNT(*) FROM vendor_reviews WHERE vendor_reviews.vendor_business_id = vendor_businesses.id) AS marketplace_review_count")
              .order(Arel.sql("marketplace_review_count DESC, vendor_businesses.business_name ASC, vendor_businesses.id ASC"))
          else
            raise ActionController::BadRequest, "sort must be one of: name, rating, reviews"
          end
        end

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

        def filter_by_distance(scope)
          supplied = %i[latitude longitude radius_km].select { |key| params[key].present? }
          return scope if supplied.empty?

          unless supplied.size == 3
            raise ActionController::BadRequest, "latitude, longitude, and radius_km must be provided together"
          end

          latitude = bounded_coordinate(:latitude, minimum: -90, maximum: 90)
          longitude = bounded_coordinate(:longitude, minimum: -180, maximum: 180)
          radius = decimal_param(:radius_km)
          unless radius.positive? && radius <= MAX_DISTANCE_KM
            raise ActionController::BadRequest, "radius_km must be greater than 0 and at most #{MAX_DISTANCE_KM}"
          end

          distance_sql = <<~SQL.squish
            6371 * ACOS(LEAST(1.0, GREATEST(-1.0,
              COS(RADIANS(:latitude)) * COS(RADIANS(latitude)) *
              COS(RADIANS(longitude) - RADIANS(:longitude)) +
              SIN(RADIANS(:latitude)) * SIN(RADIANS(latitude))
            )))
          SQL
          condition = ActiveRecord::Base.sanitize_sql_array([
            "(#{distance_sql}) <= :radius + COALESCE(coverage_radius_km, 0)",
            latitude: latitude,
            longitude: longitude,
            radius: radius
          ])

          matching_areas = VendorServiceArea.where.not(latitude: nil).where.not(longitude: nil).where(condition)
          scope.joins(:vendor_service_areas)
               .where(vendor_service_areas: { id: matching_areas.select(:id) })
        end

        def bounded_coordinate(key, minimum:, maximum:)
          value = decimal_param(key)
          unless value.between?(minimum, maximum)
            raise ActionController::BadRequest, "#{key} must be between #{minimum} and #{maximum}"
          end

          value
        end

        def decimal_param(key)
          Float(params[key].to_s, exception: false).tap do |value|
            unless value&.finite?
              raise ActionController::BadRequest, "#{key} must be a valid number"
            end
          end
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
            rating_average: vendor.vendor_reviews.any? ? vendor.vendor_reviews.sum(&:rating).to_f / vendor.vendor_reviews.size : nil,
            review_count: vendor.vendor_reviews.size,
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
