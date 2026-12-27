module Api
  module V1
    module Marketplace
      class VendorOnboardingController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!

        def show
          memberships = current_user.vendor_memberships.active
            .includes(vendor_business: [ :service_categories, :vendor_service_areas ])
            .order(:created_at, :id)

          render json: {
            account: {
              email: current_user.email,
              email_verified: current_user.email_verified_at.present?,
              email_verified_at: current_user.email_verified_at
            },
            businesses: memberships.map do |membership|
              business = membership.vendor_business
              categories_count = business.service_categories.active.count
              service_areas_count = business.vendor_service_areas.count

              {
                id: business.id,
                name: business.business_name,
                status: business.status,
                registered_at: business.created_at,
                reviewed_at: business.verified_at,
                profile: {
                  description_complete: business.description.present?,
                  website_complete: business.website_url.present?,
                  service_categories_count: categories_count,
                  service_areas_count: service_areas_count,
                  registration_details_complete: business.registration_number.present?
                },
                next_steps: onboarding_next_steps(business, categories_count, service_areas_count)
              }
            end
          }
        end

        private

        def onboarding_next_steps(business, categories_count, service_areas_count)
          steps = []
          steps << "Complete your business description" if business.description.blank?
          steps << "Choose the services your business provides" if categories_count.zero?
          steps << "Add your operating service areas" if service_areas_count.zero?
          steps << "Wait for the PropaKeep team to review your business" if business.status == "pending"
          steps << "Contact support if your business was rejected" if business.status == "rejected"
          steps << "Contact support if your business access is suspended" if business.status == "suspended"
          steps
        end
      end
    end
  end
end
