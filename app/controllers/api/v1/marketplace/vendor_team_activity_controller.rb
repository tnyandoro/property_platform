module Api
  module V1
    module Marketplace
      class VendorTeamActivityController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_actor_membership

        def index
          return render_forbidden unless %w[owner manager].include?(@actor_membership.role)

          events = @vendor_business.vendor_team_activity_events.includes(:actor).recent.limit(50)
          render json: { data: events.map { |event| serialize(event) } }
        end

        private

        def set_actor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @actor_membership = current_user.vendor_memberships.active.find_by(
            vendor_business_id: params[:vendor_business_id]
          )
          return render_forbidden unless @actor_membership

          @vendor_business = @actor_membership.vendor_business
        end

        def serialize(event)
          actor_name = event.actor && [ event.actor.first_name, event.actor.last_name ].compact.join(" ")
          {
            id: event.id,
            event_type: event.event_type,
            subject_type: event.subject_type,
            metadata: event.metadata,
            actor_name: actor_name.presence || "System",
            occurred_at: event.occurred_at
          }
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end
      end
    end
  end
end
