module Api
  module V1
    module Platform
      class VendorVerificationApplicationsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :require_platform_administrator!
        before_action :set_application, only: %i[show approve reject]

        def index
          applications = VendorVerificationApplication.submitted
            .includes(:vendor_business, :submitted_by, :vendor_verification_documents)
            .recent.limit(100)

          render json: { data: applications.map { |application| serialize(application) } }
        end

        def show
          render json: { data: serialize(@application) }
        end

        def history
          business = VendorBusiness.find(params[:vendor_business_id])
          applications = business.vendor_verification_applications
            .includes(:submitted_by, :vendor_verification_documents, :vendor_verification_review)
            .recent.limit(100)

          render json: {
            vendor_business_id: business.id,
            data: applications.map { |application| serialize(application) }
          }
        end

        def approve
          application = VendorVerificationDecision.call(
            application_id: @application.id,
            reviewer: current_user,
            decision: "approved",
            notes: params[:notes]
          )

          render json: { data: serialize(application) }
        rescue VendorVerificationDecision::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def reject
          application = VendorVerificationDecision.call(
            application_id: @application.id,
            reviewer: current_user,
            decision: "rejected",
            notes: params[:notes]
          )

          render json: { data: serialize(application) }
        rescue VendorVerificationDecision::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        private

        def require_platform_administrator!
          return if Current.workspace == "management" && current_user&.platform_administrator?

          render json: { error: "Platform administrator access required" }, status: :forbidden
        end

        def set_application
          @application = VendorVerificationApplication.includes(
            :vendor_business, :submitted_by, :vendor_verification_documents,
            :vendor_verification_review
          ).find(params[:id])
        end

        def serialize(application)
          review = application.vendor_verification_review
          {
            id: application.id,
            status: application.status,
            submitted_at: application.submitted_at,
            decided_at: application.decided_at,
            submitted_by: application.submitted_by && {
              id: application.submitted_by.id,
              email: application.submitted_by.email
            },
            vendor_business: {
              id: application.vendor_business.id,
              name: application.vendor_business.business_name,
              slug: application.vendor_business.slug,
              status: application.vendor_business.status,
              country_iso_code: application.vendor_business.country.iso_code
            },
            profile_snapshot: application.profile_snapshot,
            documents: application.vendor_verification_documents.map do |document|
              {
                id: document.id,
                document_type: document.document_type,
                original_filename: document.original_filename,
                content_type: document.content_type,
                byte_size: document.byte_size,
                scan_status: document.scan_status,
                created_at: document.created_at,
                download_path: "/api/v1/platform/vendor_verification_documents/#{document.id}/download"
              }
            end,
            review: review && {
              decision: review.decision,
              notes: review.notes,
              reviewed_by_id: review.reviewed_by_id,
              reviewed_at: review.reviewed_at
            }
          }
        end
      end
    end
  end
end
