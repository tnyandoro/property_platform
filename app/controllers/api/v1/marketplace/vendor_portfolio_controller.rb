module Api
  module V1
    module Marketplace
      class VendorPortfolioController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        skip_before_action :authenticate_user!, only: :index_public
        before_action :set_vendor_membership, except: :index_public
        before_action :set_portfolio_item, only: %i[update destroy]

        def index_public
          vendor = VendorBusiness.active.find_by!(slug: params[:vendor_slug])
          render json: { data: serialize_items(vendor.vendor_portfolio_items.published) }
        end

        def index
          render json: { data: serialize_items(@vendor_business.vendor_portfolio_items.ordered) }
        end

        def create
          return render_forbidden unless manager?

          item = @vendor_business.vendor_portfolio_items.new(item_params)
          attach_photo(item)
          set_publication(item)
          if item.save
            render json: { data: serialize_item(item) }, status: :created
          else
            render json: { errors: item.errors.full_messages }, status: :unprocessable_entity
          end
        rescue SafeImageUpload::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
        end

        def update
          return render_forbidden unless manager?

          @portfolio_item.assign_attributes(item_params)
          attach_photo(@portfolio_item) if params[:file].present?
          set_publication(@portfolio_item)
          if @portfolio_item.save
            render json: { data: serialize_item(@portfolio_item) }
          else
            render json: { errors: @portfolio_item.errors.full_messages }, status: :unprocessable_entity
          end
        rescue SafeImageUpload::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
        end

        def destroy
          return render_forbidden unless manager?

          @portfolio_item.destroy!
          head :no_content
        end

        private

        def set_vendor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @vendor_membership = current_user.vendor_memberships.active
            .includes(:vendor_business).find_by(vendor_business_id: params[:vendor_business_id])
          return render_forbidden unless @vendor_membership

          @vendor_business = @vendor_membership.vendor_business
        end

        def set_portfolio_item
          @portfolio_item = @vendor_business.vendor_portfolio_items.find(params[:id])
        end

        def manager?
          %w[owner manager].include?(@vendor_membership.role)
        end

        def item_params
          params.permit(:title, :description, :completed_on, :service_category_id, :position)
        end

        def attach_photo(item)
          file = params[:file]
          raise SafeImageUpload::Error, "A project image is required." unless file.is_a?(ActionDispatch::Http::UploadedFile)

          upload = SafeImageUpload.call(
            file: file,
            allowed_types: VendorPortfolioItem::PHOTO_TYPES,
            max_size: VendorPortfolioItem::MAX_PHOTO_SIZE
          )
          item.photo.attach(io: upload.io, filename: upload.filename, content_type: upload.content_type)
        end

        def set_publication(item)
          return unless params.key?(:published)

          if ActiveModel::Type::Boolean.new.cast(params[:published])
            item.published_at ||= Time.current
            item.published_by = current_user
          else
            item.published_at = nil
            item.published_by = nil
          end
        end

        def serialize_items(items)
          items.map { |item| serialize_item(item) }
        end

        def serialize_item(item)
          {
            id: item.id,
            title: item.title,
            description: item.description,
            completed_on: item.completed_on,
            position: item.position,
            published_at: item.published_at,
            service_category: item.service_category && {
              id: item.service_category.id,
              name: item.service_category.name,
              slug: item.service_category.slug
            },
            photo_url: item.photo.attached? ? "#{request.base_url}#{Rails.application.routes.url_helpers.rails_blob_path(item.photo, only_path: true)}" : nil
          }
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end
      end
    end
  end
end
