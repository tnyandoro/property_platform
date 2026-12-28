module Api
  module V1
    module Marketplace
      class VendorAppointmentsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        skip_before_action :authenticate_user!, only: %i[availability available_slots create]
        before_action :authenticate_optional_user!, only: :create
        before_action :set_public_vendor, only: %i[availability available_slots create]
        before_action :set_vendor_membership, except: %i[availability available_slots create customer_index export_customer_calendar customer_cancel customer_reschedule customer_feedback]
        before_action :set_appointment, only: %i[respond complete customer_cancel vendor_cancel customer_reschedule customer_feedback respond_reschedule respond_to_customer_feedback]

        def availability
          render json: {
            data: {
              time_zone: @vendor.time_zone,
              weekly_rules: serialize_rules(@vendor.vendor_availability_rules.active.order(:weekday, :starts_at)),
              exceptions: serialize_exceptions(@vendor.vendor_availability_exceptions.where(exception_on: Date.current..30.days.from_now.to_date).order(:exception_on))
            }
          }
        end

        def available_slots
          from_date = params[:from].present? ? Date.iso8601(params[:from]) : Date.current
          to_date = params[:to].present? ? Date.iso8601(params[:to]) : from_date
          duration = params[:duration_minutes].present? ? params[:duration_minutes].to_i : 60
          unless (to_date - from_date).to_i.between?(0, VendorAppointmentAvailableSlots::MAX_RANGE_DAYS - 1) &&
              VendorAppointment::DURATIONS.include?(duration)
            return render json: { error: "Choose a date range of up to 14 days and a supported appointment duration." }, status: :bad_request
          end

          slots = VendorAppointmentAvailableSlots.new(
            vendor: @vendor, from_date: from_date, to_date: to_date, duration_minutes: duration
          ).call
          render json: { data: { time_zone: @vendor.time_zone, slots: slots } }
        rescue Date::Error
          render json: { error: "Dates must use YYYY-MM-DD format." }, status: :bad_request
        end

        def create
          attributes = appointment_params
          return render_booking_rate_limit unless booking_ip_rate_limit_allowed?
          return render_booking_rate_limit unless booking_email_rate_limit_allowed?(attributes[:customer_email])

          appointment = @vendor.vendor_appointments.new(
            attributes.merge(user: current_user, starts_at: parse_starts_at(attributes[:starts_at]))
          )
          if appointment.save
            render json: { data: serialize_appointment(appointment, include_contact: false) }, status: :created
          else
            render json: { errors: appointment.errors.full_messages }, status: :unprocessable_entity
          end
        rescue ArgumentError
          render json: { error: "starts_at must be a valid ISO 8601 timestamp." }, status: :bad_request
        end

        def customer_index
          return render_unauthorized unless current_user

          appointments = VendorAppointment.where(user: current_user).includes(:vendor_business).order(starts_at: :desc).limit(100)
          render json: { data: appointments.map { |appointment| serialize_appointment(appointment, include_contact: false) } }
        end

        def export_customer_calendar
          return render_unauthorized unless current_user

          appointments = VendorAppointment.where(user: current_user, status: %w[requested confirmed])
            .where("starts_at >= ?", Time.current).includes(:vendor_business).order(:starts_at)
          calendar = VendorAppointmentCalendar.new(appointments, calendar_name: "My PropaKeep Appointments").render
          send_data calendar, filename: "propakeep-appointments.ics",
            type: "text/calendar; charset=utf-8", disposition: "attachment"
        end

        def export_vendor_calendar
          return render_forbidden unless manager?

          appointments = @vendor_business.vendor_appointments.where(status: %w[requested confirmed])
            .where("starts_at >= ?", Time.current).includes(:vendor_business).order(:starts_at)
          calendar = VendorAppointmentCalendar.new(
            appointments,
            calendar_name: "#{@vendor_business.business_name} Appointments",
            include_customer_details: true
          ).render
          send_data calendar, filename: "#{@vendor_business.slug}-appointments.ics",
            type: "text/calendar; charset=utf-8", disposition: "attachment"
        end

        def customer_cancel
          return render_unauthorized unless current_user
          return render_forbidden unless @appointment.user_id == current_user.id

          reason = params[:reason].to_s.strip
          return render json: { error: "Cancellation reason must be 500 characters or fewer." }, status: :unprocessable_entity if reason.length > 500

          @appointment.cancel!(reason: reason)
          render json: { data: serialize_appointment(@appointment, include_contact: false) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        end

        def vendor_cancel
          return render_forbidden unless manager?

          reason = params[:reason].to_s.strip
          return render json: { error: "Cancellation reason must be 500 characters or fewer." }, status: :unprocessable_entity if reason.length > 500

          @appointment.cancel!(reason: reason, cancelled_by: "vendor")
          render json: { data: serialize_appointment(@appointment, include_contact: true) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        end

        def customer_feedback
          return render_unauthorized unless current_user
          return render_forbidden unless @appointment.user_id == current_user.id

          attributes = params.require(:feedback).permit(:rating, :feedback)
          @appointment.submit_customer_feedback!(rating: attributes[:rating], feedback: attributes[:feedback].to_s.strip)
          render json: { data: serialize_appointment(@appointment, include_contact: false) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        rescue ActionController::ParameterMissing
          render json: { error: "feedback details are required." }, status: :bad_request
        end

        def customer_reschedule
          return render_unauthorized unless current_user
          return render_forbidden unless @appointment.user_id == current_user.id

          attributes = reschedule_params
          @appointment.request_reschedule!(
            starts_at: parse_starts_at(attributes[:starts_at]),
            duration_minutes: attributes[:duration_minutes]
          )
          render json: { data: serialize_appointment(@appointment.reload, include_contact: false) }
        rescue ArgumentError
          render json: { error: "starts_at must be a valid ISO 8601 timestamp." }, status: :bad_request
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        rescue ActionController::ParameterMissing
          render json: { error: "reschedule details are required." }, status: :bad_request
        end

        def availability_management
          return render_forbidden unless manager?

          render json: {
            data: {
              time_zone: @vendor_business.time_zone,
              weekly_rules: serialize_rules(@vendor_business.vendor_availability_rules.order(:weekday, :starts_at)),
              exceptions: serialize_exceptions(@vendor_business.vendor_availability_exceptions.order(exception_on: :desc).limit(90))
            }
          }
        end

        def create_rule
          return render_forbidden unless manager?

          rule = @vendor_business.vendor_availability_rules.new(rule_params)
          if rule.save
            render json: { data: serialize_rule(rule) }, status: :created
          else
            render json: { errors: rule.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def update_rule
          return render_forbidden unless manager?

          rule = @vendor_business.vendor_availability_rules.find(params[:id])
          if rule.update(rule_params)
            render json: { data: serialize_rule(rule) }
          else
            render json: { errors: rule.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def destroy_rule
          return render_forbidden unless manager?

          @vendor_business.vendor_availability_rules.find(params[:id]).destroy!
          head :no_content
        end

        def create_exception
          return render_forbidden unless manager?

          exception = @vendor_business.vendor_availability_exceptions.new(exception_params)
          if exception.save
            render json: { data: serialize_exception(exception) }, status: :created
          else
            render json: { errors: exception.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def destroy_exception
          return render_forbidden unless manager?

          @vendor_business.vendor_availability_exceptions.find(params[:id]).destroy!
          head :no_content
        end

        def vendor_index
          appointments = @vendor_business.vendor_appointments.order(starts_at: :asc).limit(100)
          appointments = appointments.where(status: params[:status]) if params[:status].present?
          if params[:status].present? && !VendorAppointment::STATUSES.include?(params[:status])
            return render json: { error: "Invalid appointment status." }, status: :bad_request
          end
          render json: { data: appointments.map { |appointment| serialize_appointment(appointment, include_contact: true) } }
        end

        def respond
          return render_forbidden unless manager?

          decision = params.require(:decision).to_s
          @appointment.respond!(decision: decision, response: params[:response].to_s.presence)
          render json: { data: serialize_appointment(@appointment, include_contact: true) }
        rescue ArgumentError
          render json: { error: "Decision must be confirmed or declined." }, status: :unprocessable_entity
        rescue ActionController::ParameterMissing
          render json: { error: "decision is required." }, status: :bad_request
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        end

        def complete
          return render_forbidden unless manager?

          @appointment.complete!
          render json: { data: serialize_appointment(@appointment, include_contact: true) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        end

        def respond_to_customer_feedback
          return render_forbidden unless manager?

          attributes = params.require(:feedback_response).permit(:response)
          @appointment.respond_to_customer_feedback!(response: attributes[:response])
          render json: { data: serialize_appointment(@appointment, include_contact: true) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        rescue ActionController::ParameterMissing
          render json: { error: "feedback response is required." }, status: :bad_request
        end

        def respond_reschedule
          return render_forbidden unless manager?

          @appointment.respond_to_reschedule!(decision: params.require(:decision).to_s)
          render json: { data: serialize_appointment(@appointment, include_contact: true) }
        rescue ArgumentError
          render json: { error: "Decision must be accepted or declined." }, status: :unprocessable_entity
        rescue ActionController::ParameterMissing
          render json: { error: "decision is required." }, status: :bad_request
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
        end


        private

        def authenticate_optional_user!
          authenticate_user! if request.headers["Authorization"].present?
        end

        def booking_ip_rate_limit_allowed?
          PasswordResetRateLimiter.allowed?(
            scope: "vendor_appointment_ip:#{@vendor.id}",
            value: request.remote_ip,
            limit: 5,
            period: 15.minutes
          )
        end

        def booking_email_rate_limit_allowed?(email)
          PasswordResetRateLimiter.allowed?(
            scope: "vendor_appointment_email:#{@vendor.id}",
            value: email.to_s.strip.downcase,
            limit: 3,
            period: 1.hour
          )
        end

        def render_booking_rate_limit
          response.set_header("Retry-After", "900")
          render json: { error: "Too many appointment requests. Please try again later." }, status: :too_many_requests
        end

        def set_public_vendor
          @vendor = VendorBusiness.active.find_by!(slug: params[:vendor_slug])
        end

        def set_vendor_membership
          return render_unauthorized unless current_user

          @vendor_membership = current_user.vendor_memberships.active
            .includes(:vendor_business).find_by(vendor_business_id: params[:vendor_business_id])
          return render_forbidden unless @vendor_membership

          @vendor_business = @vendor_membership.vendor_business
        end

        def set_appointment
          @appointment = if %w[customer_cancel customer_reschedule customer_feedback].include?(action_name)
            VendorAppointment.find_by(id: params[:id], user_id: current_user&.id)
          else
            @vendor_business&.vendor_appointments&.find_by(id: params[:id])
          end
          raise ActiveRecord::RecordNotFound unless @appointment
        end

        def reschedule_params
          params.require(:reschedule).permit(:starts_at, :duration_minutes)
        end

        def appointment_params
          params.require(:appointment).permit(
            :customer_name, :customer_email, :customer_phone, :subject, :message,
            :starts_at, :duration_minutes
          )
        end

        def rule_params
          params.require(:rule).permit(:weekday, :starts_at, :ends_at, :active)
        end

        def exception_params
          params.require(:exception).permit(:exception_on, :available, :starts_at, :ends_at, :note)
        end

        def parse_starts_at(value)
          Time.iso8601(value.to_s)
        end

        def manager?
          %w[owner manager].include?(@vendor_membership.role)
        end

        def serialize_rules(rules)
          rules.map { |rule| serialize_rule(rule) }
        end

        def serialize_rule(rule)
          { id: rule.id, weekday: rule.weekday, starts_at: rule.starts_at.strftime("%H:%M"), ends_at: rule.ends_at.strftime("%H:%M"), active: rule.active }
        end

        def serialize_exceptions(exceptions)
          exceptions.map { |exception| serialize_exception(exception) }
        end

        def serialize_exception(exception)
          { id: exception.id, exception_on: exception.exception_on, available: exception.available, starts_at: exception.starts_at&.strftime("%H:%M"), ends_at: exception.ends_at&.strftime("%H:%M"), note: exception.note }
        end

        def serialize_appointment(appointment, include_contact:)
          payload = {
            id: appointment.id,
            vendor_business: { id: appointment.vendor_business_id, name: appointment.vendor_business.business_name, slug: appointment.vendor_business.slug },
            subject: appointment.subject,
            message: appointment.message,
            starts_at: appointment.starts_at,
            duration_minutes: appointment.duration_minutes,
            status: appointment.status,
            vendor_response: appointment.vendor_response,
            cancellation_reason: appointment.cancellation_reason,
            cancellation_initiator: appointment.cancellation_initiator,
            customer_rating: appointment.customer_rating,
            customer_feedback: appointment.customer_feedback,
            vendor_feedback_response: appointment.vendor_feedback_response,
            vendor_feedback_responded_at: appointment.vendor_feedback_responded_at,
            created_at: appointment.created_at
          }
          if appointment.reschedule_requested_at.present?
            payload[:reschedule_request] = {
              starts_at: appointment.reschedule_requested_starts_at,
              duration_minutes: appointment.reschedule_requested_duration_minutes,
              requested_at: appointment.reschedule_requested_at
            }
          end
          if include_contact
            payload[:customer] = { name: appointment.customer_name, email: appointment.customer_email, phone: appointment.customer_phone }
          end
          payload
        end

        def render_unauthorized
          render json: { error: "Authentication required" }, status: :unauthorized
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end
      end
    end
  end
end
