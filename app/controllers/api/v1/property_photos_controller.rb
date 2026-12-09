require "uri"

module Api
  module V1
    # POST /api/v1/properties/:property_id/photos
    class PropertyPhotosController < PropertyResourcesController
      include PropertyManagerAuthorization

      def show
        return head :not_found if property.cover_photo_url.blank?

        photo_uri = URI.parse(property.cover_photo_url)

        unless photo_uri.is_a?(URI::HTTPS) &&
               photo_uri.host == "res.cloudinary.com" &&
               photo_uri.port == 443 &&
               photo_uri.userinfo.nil?
          return head :not_found
        end

        redirect_to photo_uri.to_s, allow_other_host: true
      rescue URI::InvalidURIError
        head :not_found
      end

      def create
        return unless authorize_active_property_manager

        blob = nil
        url = nil
        file = params[:file]
        return render json: { error: "file param is required" },
                      status: :bad_request unless file.is_a?(ActionDispatch::Http::UploadedFile)
        return render json: { error: PHOTO_SIZE_ERROR },
                      status: :payload_too_large if file.size > MAX_PHOTO_UPLOAD_SIZE

        upload = SafeImageUpload.call(
          file: file,
          allowed_types: PropertyPhoto::PHOTO_TYPES,
          max_size: MAX_PHOTO_UPLOAD_SIZE
        )

        blob = ActiveStorage::Blob.create_and_upload!(
          io: upload.io,
          filename: upload.filename,
          content_type: upload.content_type
        )

        url = blob.url(expires_in: 10.years)
        property.update!(cover_photo_url: url)
        render json: { cover_photo_url: url }
      rescue UploadProcessingLimiter::Busy => error
        response.set_header("Retry-After", "2")
        render json: { error: error.message }, status: :service_unavailable
      rescue SafeImageUpload::Error => error
        render json: { error: error.message }, status: :unprocessable_entity
      rescue ActiveRecord::RecordInvalid => error
        render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
      ensure
        blob&.purge unless property&.cover_photo_url == url && url.present?
      end
    end
  end
end
