module Api
  module V1
    module Tenant
      class MaintenanceRequestDocumentsController < BaseController
        ALLOWED_TYPES = %w[application/pdf image/jpeg image/png image/webp].freeze
        MAX_SIZE = 10 * 1024 * 1024

        def index
          request = tenant_requests.find(params[:maintenance_request_id])
          documents = request.documents.where(visibility: "tenant_visible").order(:created_at)
          render json: documents.map { |document| document_payload(document) }
        end

        def create
          request = tenant_requests.find(params[:maintenance_request_id])
          file = params[:file]
          return render json: { error: "file param is required" }, status: :bad_request unless file.is_a?(ActionDispatch::Http::UploadedFile)
          return render json: { error: "Document must be 10 MiB or smaller." }, status: :payload_too_large if file.size > MAX_SIZE
          return render json: { error: "Unsupported document file type." }, status: :unprocessable_entity unless ALLOWED_TYPES.include?(detected_content_type(file))

          blob = ActiveStorage::Blob.create_and_upload!(
            io: file,
            filename: file.original_filename,
            content_type: file.content_type
          )
          document = request.documents.create!(
            organization: current_organization,
            property: request.property,
            uploaded_by: current_user,
            document_type: "other",
            title: params[:title].to_s.strip.presence || file.original_filename,
            description: params[:description],
            storage_key: blob.key,
            content_type: blob.content_type,
            file_size_bytes: blob.byte_size,
            visibility: "tenant_visible",
            published_by: current_user,
            published_at: Time.current
          )

          render json: document_payload(document), status: :created
        rescue ActiveRecord::RecordInvalid => error
          blob&.purge
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        private

        def tenant_requests
          MaintenanceRequest.where(
            organization_id: current_organization.id,
            lease_id: eligible_leases.select(:id),
            reported_by_id: current_user.id,
            source_type: "tenant_request"
          )
        end

        def document_payload(document)
          blob = ActiveStorage::Blob.find_by(key: document.storage_key)
          {
            id: document.id,
            title: document.title,
            document_type: document.document_type,
            content_type: document.content_type,
            file_size_bytes: document.file_size_bytes,
            download_url: "/api/v1/tenant/documents/#{document.id}/download",
            created_at: document.created_at
          }
        end
      end
    end
  end
end
