module Api
  module V1
    module Tenant
      class ProfileController < BaseController
        def show
          render json: profile_payload
        end

        def update
          @tenant_profile.assign_attributes(profile_params)

          if params[:profile_photo].present?
            file = params[:profile_photo]
            unless file.is_a?(ActionDispatch::Http::UploadedFile)
              return render json: { error: "profile_photo must be an uploaded image" }, status: :bad_request
            end
            if file.size > TenantProfile::MAX_PROFILE_PHOTO_SIZE
              return render json: { error: "Profile photo must be 10 MiB or smaller." }, status: :payload_too_large
            end

            upload = SafeImageUpload.call(
              file: file,
              allowed_types: TenantProfile::PROFILE_PHOTO_TYPES,
              max_size: TenantProfile::MAX_PROFILE_PHOTO_SIZE
            )
            @tenant_profile.profile_photo.attach(
              io: upload.io,
              filename: upload.filename,
              content_type: upload.content_type
            )
          end

          @tenant_profile.save!
          current_user.update!(first_name: params.dig(:profile, :first_name), last_name: params.dig(:profile, :last_name)) if params.dig(:profile, :first_name).present? || params.dig(:profile, :last_name).present?
          render json: profile_payload
        rescue UploadProcessingLimiter::Busy => error
          response.set_header("Retry-After", "2")
          render json: { error: error.message }, status: :service_unavailable
        rescue SafeImageUpload::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        private

        def profile_params
          params.require(:profile).permit(:phone_number)
        end

        def profile_payload
          {
            first_name: current_user.first_name,
            last_name: current_user.last_name,
            email: current_user.email,
            phone_number: @tenant_profile.phone_number,
            tenant_reference: @tenant_profile.tenant_reference
          }
        end
      end
    end
  end
end
