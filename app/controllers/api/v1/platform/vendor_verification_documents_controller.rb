module Api
  module V1
    module Platform
      class VendorVerificationDocumentsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :require_platform_administrator!

        def download
          document = VendorVerificationDocument.includes(
            vendor_verification_application: :vendor_business
          ).find(params[:id])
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

        def require_platform_administrator!
          return if Current.workspace == "management" && current_user&.platform_administrator?

          render json: { error: "Platform administrator access required" }, status: :forbidden
        end
      end
    end
  end
end
