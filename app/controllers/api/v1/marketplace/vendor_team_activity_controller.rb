require "csv"

module Api
  module V1
    module Marketplace
      class VendorTeamActivityController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_actor_membership

        def export_csv
          return render_forbidden unless %w[owner manager].include?(@actor_membership.role)

          start_date, end_date = activity_date_range
          return if performed?

          events = filtered_events.includes(:actor).recent
          events = events.where("occurred_at >= ?", start_date.beginning_of_day) if start_date
          events = events.where("occurred_at <= ?", end_date.end_of_day) if end_date

          csv = CSV.generate do |output|
            output << %w[id event_type actor subject_type subject_id occurred_at metadata]
            events.each do |event|
              output << [
                event.id, csv_safe(event.event_type), csv_safe(actor_name(event)),
                csv_safe(event.subject_type), event.subject_id, event.occurred_at.iso8601,
                csv_safe(event.metadata.to_json)
              ]
            end
          end

          send_data csv, filename: "#{@vendor_business.slug}-team-activity.csv",
            type: "text/csv; charset=utf-8", disposition: "attachment"
        end

        def index
          return render_forbidden unless %w[owner manager].include?(@actor_membership.role)

          start_date, end_date = activity_date_range
          return if performed?

          events = filtered_events.includes(:actor).recent
          events = events.where("occurred_at >= ?", start_date.beginning_of_day) if start_date
          events = events.where("occurred_at <= ?", end_date.end_of_day) if end_date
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

        def activity_date_range
          start_date = parse_activity_date(:start_date)
          end_date = parse_activity_date(:end_date)
          return [ nil, nil ] if performed?

          if (params[:start_date].present? && start_date.nil?) || (params[:end_date].present? && end_date.nil?)
            render json: { error: "Dates must use YYYY-MM-DD format" }, status: :unprocessable_entity
            return
          end

          if start_date && end_date && start_date > end_date
            render json: { error: "Start date must be on or before end date" }, status: :unprocessable_entity
            return
          end

          [ start_date, end_date ]
        end

        def parse_activity_date(parameter)
          Date.iso8601(params[parameter]) if params[parameter].present?
        rescue Date::Error
          nil
        end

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

        def actor_name(event)
          event.actor && [ event.actor.first_name, event.actor.last_name ].compact.join(" ")
        end

        def csv_safe(value)
          text = value.to_s
          text.match?(/\A[=+\-@\t\r]/) ? "'#{text}" : text
        end

        def serialize(event)
          actor_name = actor_name(event)
          {
            id: event.id,
            event_type: event.event_type,
            subject_type: event.subject_type,
            subject_id: event.subject_id,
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
