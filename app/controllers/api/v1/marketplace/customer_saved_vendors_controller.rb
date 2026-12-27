module Api
  module V1
    module Marketplace
      class CustomerSavedVendorsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!

        def index
          saved = current_user.customer_saved_vendors
            .joins(:vendor_business)
            .where(vendor_businesses: { status: "verified" })
            .includes(vendor_business: [:country, :service_categories, :vendor_reviews])
            .order(created_at: :desc, id: :desc)

          render json: { data: saved.map { |record| serialize_vendor(record.vendor_business, saved_at: record.created_at) } }
        end

        def create
          vendor = VendorBusiness.active.find(params.require(:vendor_business_id))
          saved = current_user.customer_saved_vendors.find_or_initialize_by(vendor_business: vendor)
          created = saved.new_record?
          saved.save! if created

          render json: {
            data: serialize_vendor(vendor, saved_at: saved.created_at)
          }, status: created ? :created : :ok
        rescue ActiveRecord::RecordNotUnique
          saved = current_user.customer_saved_vendors.find_by!(vendor_business_id: vendor.id)
          render json: { data: serialize_vendor(vendor, saved_at: saved.created_at) }
        rescue ActionController::ParameterMissing
          render json: { error: "vendor_business_id is required." }, status: :bad_request
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def destroy
          current_user.customer_saved_vendors.find_by!(vendor_business_id: params[:vendor_business_id]).destroy!
          head :no_content
        end

        private

        def serialize_vendor(vendor, saved_at:)
          reviews = vendor.vendor_reviews
          {
            id: vendor.id,
            name: vendor.business_name,
            slug: vendor.slug,
            description: vendor.description,
            country: { iso_code: vendor.country.iso_code, name: vendor.country.name },
            service_categories: vendor.service_categories.select(&:active?).sort_by { |category| [category.position, category.name] }
              .map { |category| { id: category.id, name: category.name, slug: category.slug } },
            rating_average: reviews.any? ? reviews.sum(&:rating).to_f / reviews.size : nil,
            review_count: reviews.size,
            saved_at: saved_at
          }
        end
      end
    end
  end
end
