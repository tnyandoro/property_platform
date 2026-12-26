module Api
  module V1
    module Marketplace
      class VendorEnquiriesController < Api::V1::ApplicationController
        skip_before_action :authenticate_user!, only: :create
        skip_before_action :require_management_workspace!

        before_action :authenticate_optional_user!, only: :create
        before_action :set_vendor, only: :create
        before_action :set_vendor_membership, only: %i[index update]

        STATUSES = VendorEnquiry::STATUSES

        def create
          return render_rate_limit if rate_limited?

          attributes = enquiry_params
          organization = nil
          property = nil

          if current_user.present?
            organization = if params[:organization_id].present?
              current_user.member_organizations.find_by(id: params[:organization_id]) ||
                (current_organization if current_organization&.id.to_s == params[:organization_id].to_s)
            else
              current_organization
            end
            return render_forbidden if params[:organization_id].present? && organization.blank?
          end

          if params[:property_id].present?
            return render_forbidden unless organization
            property = organization.properties.find_by(id: params[:property_id])
            return render_forbidden unless property
            unless current_user.authorized_for_property?(property, "view_owner_portfolio")
              return render_forbidden
            end
          end

          enquiry = @vendor.vendor_enquiries.new(
            attributes.merge(
              user: current_user,
              organization: organization,
              property: property,
              source: property.present? ? "property" : (organization.present? ? "organization" : "marketplace")
            )
          )

          if enquiry.save
            render json: { data: serialize_enquiry(enquiry, include_contact: false) }, status: :created
          else
            render json: { errors: enquiry.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def index
          enquiries = @vendor_membership.vendor_business.vendor_enquiries.includes(:service_category, :organization, :property, :user).recent
          enquiries = enquiries.where(status: params[:status]) if params[:status].present?
          unless params[:status].blank? || STATUSES.include?(params[:status])
            return render json: { error: "Invalid enquiry status." }, status: :bad_request
          end

          render json: { data: enquiries.limit(100).map { |enquiry| serialize_enquiry(enquiry, include_contact: true) } }
        end

        def update
          unless %w[owner manager].include?(@vendor_membership.role)
            return render_forbidden
          end

          enquiry = @vendor_membership.vendor_business.vendor_enquiries.find(params[:id])
          status = params.require(:status).to_s
          unless STATUSES.include?(status)
            return render json: { error: "Invalid enquiry status." }, status: :unprocessable_entity
          end

          if enquiry.update(status: status)
            render json: { data: serialize_enquiry(enquiry, include_contact: true) }
          else
            render json: { errors: enquiry.errors.full_messages }, status: :unprocessable_entity
          end
        rescue ActionController::ParameterMissing
          render json: { error: "status is required." }, status: :bad_request
        end

        private

        def authenticate_optional_user!
          authenticate_user! if request.headers["Authorization"].present?
        end

        def set_vendor
          @vendor = VendorBusiness.active.find_by!(slug: params[:vendor_slug])
        end

        def set_vendor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @vendor_membership = current_user.vendor_memberships.active.includes(:vendor_business)
            .find_by(vendor_business_id: params[:vendor_business_id])
          return if @vendor_membership

          render_forbidden
        end

        def enquiry_params
          params.require(:enquiry).permit(
            :service_category_id, :contact_name, :contact_email, :contact_phone, :subject, :message
          )
        end

        def rate_limited?
          key = "vendor-enquiry:#{request.remote_ip}:#{@vendor.id}"
          count = Rails.cache.increment(key, 1, expires_in: 15.minutes)
          count && count > 5
        end

        def render_rate_limit
          response.set_header("Retry-After", "900")
          render json: { error: "Too many enquiries. Please try again later." }, status: :too_many_requests
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end

        def serialize_enquiry(enquiry, include_contact:)
          payload = {
            id: enquiry.id,
            vendor_business_id: enquiry.vendor_business_id,
            service_category: enquiry.service_category && {
              id: enquiry.service_category.id, name: enquiry.service_category.name
            },
            subject: enquiry.subject,
            message: enquiry.message,
            status: enquiry.status,
            source: enquiry.source,
            organization_id: enquiry.organization_id,
            property_id: enquiry.property_id,
            created_at: enquiry.created_at
          }
          if include_contact
            payload[:contact] = {
              name: enquiry.contact_name,
              email: enquiry.contact_email,
              phone: enquiry.contact_phone
            }
          end
          payload
        end
      end
    end
  end
end
