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

          redirect_to rails_blob_url(photo.photo, disposition: "inline"), allow_other_host: true
        end
      end
    end
  end
end
