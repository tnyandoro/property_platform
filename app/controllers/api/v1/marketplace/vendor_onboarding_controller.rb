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
              application = business.vendor_verification_applications
                .includes(:vendor_verification_review, :vendor_verification_documents).recent.first
              can_manage_verification = %w[owner manager].include?(membership.role)
              categories_count = business.service_categories.active.count
              service_areas_count = business.vendor_service_areas.count
              profile = profile_readiness(business, categories_count, service_areas_count)

              {
                id: business.id,
                name: business.business_name,
                status: business.status,
                registered_at: business.created_at,
                reviewed_at: business.verified_at,
                verification: verification_summary(application, can_manage_verification),
                profile: profile,
                readiness: {
                  completed_steps: profile.values.count(true),
                  total_steps: profile.size,
                  percentage: ((profile.values.count(true).to_f / profile.size) * 100).round,
                  complete: profile.values.all?
                },
                next_steps: onboarding_next_steps(
                  business, application, categories_count, service_areas_count,
                  current_user.email_verified_at.present?
                )
              }
            end
          }
        end

        private

        def verification_summary(application, can_manage)
          return unless application

          review = application.vendor_verification_review
          {
            application_id: application.id,
            application_status: application.status,
            submitted_at: application.submitted_at,
            decided_at: application.decided_at,
            rejection_reason: can_manage && review&.decision == "rejected" ? review.notes : nil,
            documents_count: can_manage ? application.vendor_verification_documents.size : nil,
            documents_scanned: can_manage ?
              application.vendor_verification_documents.all? { |document| document.scan_status == "clean" } : nil
          }
        end

        def profile_readiness(business, categories_count, service_areas_count)
          {
            description_complete: business.description.present?,
            website_complete: business.website_url.present?,
            service_categories_complete: categories_count.positive?,
            service_areas_complete: service_areas_count.positive?,
            registration_details_complete: business.registration_number.present? && business.registration_country_id.present?
          }
        end

        def onboarding_next_steps(business, application, categories_count, service_areas_count, email_verified)
          steps = []
          steps << "Verify your account email" unless email_verified
          steps << "Complete your business description" if business.description.blank?
          steps << "Add your business website" if business.website_url.blank?
          steps << "Choose the services your business provides" if categories_count.zero?
          steps << "Add your operating service areas" if service_areas_count.zero?
          steps << "Add your business registration details" unless business.registration_number.present? && business.registration_country_id.present?
          if application&.status == "draft"
            steps << "Upload your verification documents and submit your application"
          elsif application&.status == "submitted"
            steps << "Wait for the PropaKeep team to review your verification application"
          elsif application&.status == "rejected"
            steps << "Update the requested information and resubmit your verification application"
          elsif business.status == "pending"
            steps << "Complete and submit your verification application"
          end
          steps << "Contact support if your business access is suspended" if business.status == "suspended"
          steps
        end
      end
    end
  end
end
