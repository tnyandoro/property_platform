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
              profile = profile_readiness(business, categories_count, service_areas_count)

              {
                id: business.id,
                name: business.business_name,
                status: business.status,
                registered_at: business.created_at,
                reviewed_at: business.verified_at,
                profile: profile,
                readiness: {
                  completed_steps: profile.values.count(true),
                  total_steps: profile.size,
                  percentage: ((profile.values.count(true).to_f / profile.size) * 100).round,
                  complete: profile.values.all?
                },
                next_steps: onboarding_next_steps(
                  business, categories_count, service_areas_count,
                  current_user.email_verified_at.present?
                )
              }
            end
          }
        end

        private

        def profile_readiness(business, categories_count, service_areas_count)
          {
            description_complete: business.description.present?,
            website_complete: business.website_url.present?,
            service_categories_complete: categories_count.positive?,
            service_areas_complete: service_areas_count.positive?,
            registration_details_complete: business.registration_number.present?
          }
        end

        def onboarding_next_steps(business, categories_count, service_areas_count, email_verified)
          steps = []
          steps << "Verify your account email" unless email_verified
          steps << "Complete your business description" if business.description.blank?
          steps << "Add your business website" if business.website_url.blank?
          steps << "Choose the services your business provides" if categories_count.zero?
          steps << "Add your operating service areas" if service_areas_count.zero?
          steps << "Add your business registration details" if business.registration_number.blank?
          steps << "Wait for the PropaKeep team to review your business" if business.status == "pending"
          steps << "Contact support if your business was rejected" if business.status == "rejected"
          steps << "Contact support if your business access is suspended" if business.status == "suspended"
          steps
        end
      end
    end
  end
end
