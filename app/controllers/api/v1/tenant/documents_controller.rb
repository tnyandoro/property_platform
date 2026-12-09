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

          blob = ActiveStorage::Blob.find_by!(key: document.storage_key)
          send_data blob.download,
            filename: blob.filename.to_s,
            type: "application/octet-stream",
            disposition: "attachment"
          set_download_security_headers
        end

        private

        def set_download_security_headers
          response.headers["X-Content-Type-Options"] = "nosniff"
          response.headers["Cache-Control"] = "private, no-store"
          response.headers["Pragma"] = "no-cache"
        end

        def document_authorized?(document)
          if document.maintenance_request_id
            lease_ids = eligible_leases.select(:id)

            return MaintenanceRequest.where(
              id: document.maintenance_request_id,
              organization_id: current_organization.id,
              lease_id: lease_ids,
              reported_by_id: current_user.id
            ).exists?
          end

          lease_ids = eligible_leases.select(:id)

          # Lease-linked documents are private to that exact tenancy. A matching
          # property alone must not grant access to another tenant's lease file.
          return lease_ids.where(id: document.lease_id).exists? if document.lease_id.present?

          return true if document.property_id &&
            eligible_leases.where(property_id: document.property_id).exists?

          false
        end
      end
    end
  end
end
