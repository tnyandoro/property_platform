module Api
  module V1
    module Marketplace
      class VendorTeamMembershipsController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        before_action :set_vendor_membership

        def index
          return render_forbidden unless manager?

          memberships = @vendor_business.vendor_memberships.includes(:user).order(:created_at, :id)
          render json: { data: memberships.map { |membership| serialize(membership) } }
        end

        def create
          return render_forbidden unless manager?

          email = params.require(:email).to_s.strip.downcase
          user = User.find_by(email: email)
          unless user&.email_verified_at.present?
            return render json: {
              error: "An existing verified PropaKeep account is required."
            }, status: :unprocessable_entity
          end

          if !owner? && params[:role].present? && params[:role] != "staff"
            return render_forbidden
          end

          role = params[:role].presence || "staff"
          if role == "manager" && !owner?
            return render json: { errors: [ "Only an owner can assign manager access." ] },
              status: :forbidden
          end

          unless %w[manager staff].include?(role)
            return render json: {
              errors: [ "New team members can only be assigned manager or staff access." ]
            }, status: :unprocessable_entity
          end

          membership = nil

          ActiveRecord::Base.transaction do
            membership = VendorMemberships::Manage.add_or_reactivate!(
              vendor_business: @vendor_business,
              actor: current_user,
              attributes: { user: user, role: role },
              required_role: :manager
            ) do |managed_membership, event_type, actor_membership|
              if actor_membership.role != "owner" && role != "staff"
                raise VendorMemberships::Manage::ForbiddenError
              end

              VendorTeamActivityEvent.record!(
                vendor_business: @vendor_business,
                actor: current_user,
                event_type: event_type,
                subject: managed_membership,
                metadata: { email: user.email, role: role }
              )
            end
          end

          render json: { data: serialize(membership) }, status: :created
        rescue VendorMemberships::Manage::ForbiddenError
          render_forbidden
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def update
          return render_forbidden unless owner?

          membership = @vendor_business.vendor_memberships.find(params[:id])

          role = params.require(:role).to_s
          unless %w[manager staff].include?(role)
            return render json: { errors: [ "Role must be manager or staff." ] },
              status: :unprocessable_entity
          end

          VendorMemberships::Manage.update!(
            membership: membership,
            actor: current_user,
            required_role: :owner
          ) do |locked_membership, previous_attributes, _actor_membership|
            raise VendorMemberships::Manage::ForbiddenError if locked_membership.owner?

            raise VendorMemberships::Manage::InvalidStateError unless locked_membership.active?

            previous_role = previous_attributes.fetch("role")
            locked_membership.update!(role: role)

            VendorTeamActivityEvent.record!(
              vendor_business: @vendor_business,
              actor: current_user,
              event_type: "member_role_changed",
              subject: locked_membership,
              metadata: {
                email: locked_membership.user.email,
                from_role: previous_role,
                to_role: role
              }
            )
          end

          render json: { data: serialize(membership) }
        rescue VendorMemberships::Manage::ForbiddenError
          render_forbidden
        rescue VendorMemberships::Manage::InvalidStateError
          render json: { errors: [ "Only active memberships can be changed." ] },
            status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def destroy
          return render_forbidden unless manager?

          membership = @vendor_business.vendor_memberships.find(params[:id])

          VendorMemberships::Manage.revoke!(
            membership: membership,
            actor: current_user,
            required_role: :manager
          ) do |locked_membership, previous_attributes, actor_membership|
            raise VendorMemberships::Manage::ForbiddenError if previous_attributes.fetch("role") == "owner"

            if actor_membership.role != "owner" && previous_attributes.fetch("role") != "staff"
              raise VendorMemberships::Manage::ForbiddenError
            end

            locked_membership.update!(status: "revoked")

            VendorTeamActivityEvent.record!(
              vendor_business: @vendor_business,
              actor: current_user,
              event_type: "member_access_revoked",
              subject: locked_membership,
              metadata: {
                email: locked_membership.user.email,
                role: previous_attributes.fetch("role")
              }
            )
          end

          render json: { data: serialize(membership) }
        rescue VendorMemberships::Manage::ForbiddenError
          render_forbidden
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        private

        def set_vendor_membership
          unless current_user
            return render json: { error: "Authentication required" }, status: :unauthorized
          end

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
