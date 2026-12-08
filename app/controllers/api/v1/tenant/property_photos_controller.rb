module Api
  module V1
    module Tenant
      class PropertyPhotosController < BaseController
        INLINE_IMAGE_TYPES = %w[image/jpeg image/png image/webp].freeze

        def download
          lease = eligible_leases.find_by(property_id: params[:property_id])
          return render_not_found unless lease

          photo = PropertyPhoto.tenant_visible
            .where(organization_id: current_organization.id, property_id: params[:property_id])
            .find(params[:photo_id])

          blob = photo.photo.blob
          disposition = INLINE_IMAGE_TYPES.include?(blob.content_type) ? "inline" : "attachment"

          send_data blob.download,
            filename: blob.filename.to_s,
            type: INLINE_IMAGE_TYPES.include?(blob.content_type) ? blob.content_type : "application/octet-stream",
            disposition: disposition
          response.headers["X-Content-Type-Options"] = "nosniff"
          response.headers["Cache-Control"] = "private, no-store"
          response.headers["Pragma"] = "no-cache"
        end
      end
    end
  end
end
