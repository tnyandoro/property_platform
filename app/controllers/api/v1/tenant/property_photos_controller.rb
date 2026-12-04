module Api
  module V1
    module Tenant
      class PropertyPhotosController < BaseController
        def download
          lease = eligible_leases.find_by(property_id: params[:property_id])
          return render_not_found unless lease

          photo = PropertyPhoto.tenant_visible
            .where(organization_id: current_organization.id, property_id: params[:property_id])
            .find(params[:photo_id])

          return render_not_found unless photo.photo.attached?

          blob = photo.photo.blob
          send_data blob.download,
            filename: blob.filename.to_s,
            type: blob.content_type,
            disposition: "inline"
        end
      end
    end
  end
end
