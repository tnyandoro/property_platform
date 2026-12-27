module Api
  module V1
    module Marketplace
      class VendorTeamActivityController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_actor_membership

        def index
          return render_forbidden unless %w[owner manager].include?(@actor_membership.role)

          events = filtered_events.includes(:actor).recent
          total_count = events.count
          current_page = [ params[:page].to_i, 1 ].max
          per_page = params[:per_page].present? ? params[:per_page].to_i.clamp(1, 100) : 25
          total_pages = (total_count.to_f / per_page).ceil

          events = events.limit(per_page).offset((current_page - 1) * per_page)
          render json: {
            data: events.map { |event| serialize(event) },
            pagination: {
              current_page: current_page,
              per_page: per_page,
              total_count: total_count,
              total_pages: total_pages
            }
          }
        end

        private

        def filtered_events
          events = @vendor_business.vendor_team_activity_events
          if params[:event_type].present?
            return events.none unless VendorTeamActivityEvent::EVENT_TYPES.include?(params[:event_type])

            events = events.where(event_type: params[:event_type])
          end

          if params[:query].present?
            term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:query].to_s.first(100))}%"
            matching_actors = User.where(
              "first_name ILIKE :term OR last_name ILIKE :term",
              term: term
            ).select(:id)
            conditions = [
              "vendor_team_activity_events.event_type ILIKE :term",
              "vendor_team_activity_events.metadata::text ILIKE :term",
              "vendor_team_activity_events.actor_id IN (:actor_ids)"
            ].join(" OR ")
            events = events.where(conditions, term: term, actor_ids: matching_actors)
          end

          events
        end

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
