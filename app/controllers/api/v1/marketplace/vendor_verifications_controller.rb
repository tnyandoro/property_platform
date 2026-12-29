module Api
  module V1
    module Marketplace
      class VendorVerificationsController < Api::V1::ApplicationController
        include VendorWorkspaceAuthorization

        skip_before_action :require_management_workspace!
        before_action :set_current_vendor_membership

        def show
          application = @vendor_business.vendor_verification_applications
            .includes(:vendor_verification_documents, :vendor_verification_review)
            .recent.first

          render json: {
            data: {
              vendor_business_id: @vendor_business.id,
              business_status: @vendor_business.status,
              application: application && serialize_application(application)
            }
          }
        end

        def submit
          return render_forbidden unless manager?

          application = VendorVerificationSubmission.call(
            vendor_business: @vendor_business,
            actor: current_user
          )

          render json: { data: serialize_application(application) }, status: :ok
        rescue VendorVerificationSubmission::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        private

        def manager?
          %w[owner manager].include?(@vendor_membership.role)
        end

        def serialize_application(application)
          review = application.vendor_verification_review
          {
            id: application.id,
            status: application.status,
            submitted_at: application.submitted_at,
            decided_at: application.decided_at,
            rejection_reason: review&.decision == "rejected" ? review.notes : nil,
            documents: application.vendor_verification_documents.order(:created_at).map do |document|
              {
                id: document.id,
                document_type: document.document_type,
                original_filename: document.original_filename,
                content_type: document.content_type,
                byte_size: document.byte_size,
                scan_status: document.scan_status,
                created_at: document.created_at
              }
            end,
            review: review && {
              decision: review.decision,
              notes: review.notes,
              reviewed_at: review.reviewed_at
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
