module Api
  module V1
    module Tenant
      class DocumentsController < BaseController
        def download
          document = Document.where(
            organization_id: current_organization.id,
            visibility: "tenant_visible"
          ).find(params[:document_id])

          authorized = document_authorized?(document)
          return render_not_found unless authorized

          blob = ActiveStorage::Blob.find_by(key: document.storage_key)
          return render_not_found unless blob

          send_data blob.download,
            filename: blob.filename.to_s,
            type: blob.content_type,
            disposition: "inline"
        end

        private

        def document_authorized?(document)
          lease_ids = eligible_leases.select(:id)
          return true if document.lease_id && lease_ids.where(id: document.lease_id).exists?
          return true if document.property_id && eligible_leases.where(property_id: document.property_id).exists?
          return true if document.maintenance_request_id &&
            MaintenanceRequest.where(
              id: document.maintenance_request_id,
              organization_id: current_organization.id,
              lease_id: lease_ids,
              reported_by_id: current_user.id
            ).exists?

          false
        end
      end
    end
  end
end
