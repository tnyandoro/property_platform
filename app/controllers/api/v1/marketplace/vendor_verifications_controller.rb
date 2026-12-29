module Api
  module V1
    module Marketplace
      class VendorVerificationsController < Api::V1::ApplicationController
        include VendorWorkspaceAuthorization

        skip_before_action :require_management_workspace!
        before_action :set_current_vendor_membership

        def show
          return render_forbidden unless manager?

          history = @vendor_business.vendor_verification_applications
            .includes(:vendor_verification_documents, :vendor_verification_review)
            .recent.limit(50)
          application = history.first

          render json: {
            data: {
              vendor_business_id: @vendor_business.id,
              business_status: @vendor_business.status,
              application: application && serialize_application(application),
              history: history.map { |item| serialize_application(item) }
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

        def create_document
          return render_forbidden unless manager?

          file = params[:file]
          return render json: { error: "A document file is required." }, status: :unprocessable_entity unless file.respond_to?(:tempfile)

          document = nil
          @vendor_business.with_lock do
            application = @vendor_business.vendor_verification_applications.lock.find_by(status: "draft")
            if application.nil? && @vendor_business.status == "rejected"
              application = @vendor_business.vendor_verification_applications.create!(status: "draft")
            end
            raise VendorVerificationSubmission::Error, "Documents can only be added to a draft verification application." unless application
            raise VendorVerificationSubmission::Error, "This business cannot accept verification documents." unless %w[pending rejected].include?(@vendor_business.status)

            attributes = VendorVerificationDocumentStorage.upload(
              file: file,
              vendor_business: @vendor_business,
              application: application
            )
            begin
              document = application.vendor_verification_documents.create!(
                **attributes,
                document_type: params[:document_type].to_s.strip,
                uploaded_by: current_user,
                scan_status: "pending"
              )
            rescue ActiveRecord::RecordInvalid
              VendorVerificationDocumentStorage.destroy_asset(
                attributes.fetch(:asset_public_id),
                attributes.fetch(:resource_type)
              )
              raise
            end
          end

          ScanVendorVerificationDocumentJob.perform_later(document.id)
          render json: { data: serialize_document(document) }, status: :created
        rescue VendorVerificationDocumentStorage::Error, VendorVerificationSubmission::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def destroy_document
          return render_forbidden unless manager?

          @vendor_business.with_lock do
            application = @vendor_business.vendor_verification_applications.lock.find(params[:application_id])
            document = application.vendor_verification_documents.lock.find(params[:id])
            raise VendorVerificationSubmission::Error, "Documents can only be removed from a draft application." unless application.status == "draft"

            VendorVerificationDocumentStorage.destroy(document)
            document.destroy!
          end

          head :no_content
        rescue VendorVerificationSubmission::Error => error
          render json: { error: error.message }, status: :conflict
        rescue VendorVerificationDocumentStorage::Error => error
          render json: { error: error.message }, status: :service_unavailable
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def download_document
          return render_forbidden unless manager?

          application = @vendor_business.vendor_verification_applications.find(params[:application_id])
          document = application.vendor_verification_documents.find(params[:id])
          io = VendorVerificationDocumentStorage.download(document)
          response.headers["Cache-Control"] = "no-store"
          response.headers["X-Content-Type-Options"] = "nosniff"
          send_data io.read,
            filename: document.original_filename,
            type: document.content_type,
            disposition: "attachment"
        rescue VendorVerificationDocumentStorage::Error => error
          render json: { error: error.message }, status: :service_unavailable
        ensure
          io&.close
        end

        private

        def manager?
          %w[owner manager].include?(@vendor_membership.role)
        end

        def serialize_document(document)
          {
            id: document.id,
            document_type: document.document_type,
            original_filename: document.original_filename,
            content_type: document.content_type,
            byte_size: document.byte_size,
            scan_status: document.scan_status,
            created_at: document.created_at,
            download_path: "/api/v1/marketplace/vendor_businesses/#{@vendor_business.id}/verification/applications/#{document.vendor_verification_application_id}/documents/#{document.id}/download"
          }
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
                created_at: document.created_at,
                download_path: "/api/v1/marketplace/vendor_businesses/#{@vendor_business.id}/verification/applications/#{application.id}/documents/#{document.id}/download"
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
