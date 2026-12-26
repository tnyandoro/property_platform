module Api
  module V1
    module Marketplace
      class VendorAppointmentsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        skip_before_action :authenticate_user!, only: %i[availability create]
        before_action :authenticate_optional_user!, only: :create
        before_action :set_public_vendor, only: %i[availability create]
        before_action :set_vendor_membership, except: %i[availability create customer_index customer_cancel]
        before_action :set_appointment, only: %i[respond customer_cancel]

        def availability
          render json: {
            data: {
              time_zone: @vendor.time_zone,
              weekly_rules: serialize_rules(@vendor.vendor_availability_rules.active.order(:weekday, :starts_at)),
              exceptions: serialize_exceptions(@vendor.vendor_availability_exceptions.where(exception_on: Date.current..30.days.from_now.to_date).order(:exception_on))
            }
          }
        end

        def create
          attributes = appointment_params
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

        def customer_cancel
          return render_unauthorized unless current_user
          return render_forbidden unless @appointment.user_id == current_user.id

          @appointment.cancel!
          render json: { data: serialize_appointment(@appointment, include_contact: false) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :conflict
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

        private

        def authenticate_optional_user!
          authenticate_user! if request.headers["Authorization"].present?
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
          @appointment = if action_name == "customer_cancel"
            VendorAppointment.find_by(id: params[:id], user_id: current_user&.id)
          else
            @vendor_business&.vendor_appointments&.find_by(id: params[:id])
          end
          raise ActiveRecord::RecordNotFound unless @appointment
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
            created_at: appointment.created_at
          }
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
