module Api
  module V1
    module Marketplace
      class VendorTeamMembershipsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_vendor_membership

        def index
          return render_forbidden unless manager?

          render json: { data: @vendor_business.vendor_memberships.includes(:user).order(:created_at, :id).map { |membership| serialize(membership) } }
        end

        def create
          return render_forbidden unless manager?

          email = params.require(:email).to_s.strip.downcase
          user = User.find_by(email: email)
          return render json: { error: "An existing verified PropaKeep account is required." }, status: :unprocessable_entity unless user&.email_verified_at.present?
          return render_forbidden if !owner? && params[:role].present? && params[:role] != "staff"

          role = params[:role].presence || "staff"
          return render json: { errors: [ "Only an owner can assign manager access." ] }, status: :forbidden if role == "manager" && !owner?
          return render json: { errors: [ "New team members can only be assigned manager or staff access." ] }, status: :unprocessable_entity unless %w[manager staff].include?(role)

          membership = @vendor_business.vendor_memberships.create!(
            user: user, role: role, status: "active", added_by: current_user
          )
          render json: { data: serialize(membership) }, status: :created
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def update
          return render_forbidden unless owner?

          membership = @vendor_business.vendor_memberships.find(params[:id])
          return render_forbidden if membership.owner?

          role = params.require(:role).to_s
          return render json: { errors: [ "Role must be manager or staff." ] }, status: :unprocessable_entity unless %w[manager staff].include?(role)

          membership.update!(role: role)
          render json: { data: serialize(membership) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def destroy
          return render_forbidden unless manager?

          membership = @vendor_business.vendor_memberships.find(params[:id])
          return render_forbidden if membership.owner?
          return render_forbidden if !owner? && membership.role != "staff"

          membership.update!(status: "revoked")
          render json: { data: serialize(membership) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        private

        def set_vendor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @actor_membership = current_user.vendor_memberships.active.find_by(
            vendor_business_id: params[:vendor_business_id]
          )
          return render_forbidden unless @actor_membership

          @vendor_business = @actor_membership.vendor_business
        end

        def owner?
          @actor_membership.role == "owner"
        end

        def manager?
          %w[owner manager].include?(@actor_membership.role)
        end

        def serialize(membership)
          {
            id: membership.id,
            user_id: membership.user_id,
            name: [ membership.user.first_name, membership.user.last_name ].join(" "),
            email: membership.user.email,
            role: membership.role,
            status: membership.status,
            added_at: membership.created_at
          }
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end
      end
    end
  end
end
