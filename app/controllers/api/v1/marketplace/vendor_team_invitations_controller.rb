
require "digest"

module Api
  module V1
    module Marketplace
      class VendorTeamInvitationsController < Api::V1::ApplicationController
        include VendorWorkspaceAuthorization

        skip_before_action :require_management_workspace!
        skip_before_action :authenticate_user!, only: :accept
        before_action :set_current_vendor_membership, except: :accept

        def index
          return render_forbidden unless manager?

          invitations = @vendor_business.vendor_team_invitations.order(created_at: :desc)
          invitations.each { |invitation| expire_if_due!(invitation) }

          render json: {
            data: invitations.map { |invitation| serialize(invitation) }
          }
        end

        def create
          return render_forbidden unless manager?

          email = params.require(:email).to_s.strip.downcase
          role = params[:role].presence || "staff"

          return invalid_role unless VendorTeamInvitation::ROLES.include?(role)
          return render_forbidden if role == "manager" && !owner?
          return invalid_email unless URI::MailTo::EMAIL_REGEXP.match?(email)
          return existing_account if User.where("LOWER(email) = ?", email).exists?
          return email_not_configured unless email_delivery_configured?

          existing = @vendor_business.vendor_team_invitations.find_by(
            email: email,
            status: "pending"
          )

          if existing
            expire_if_due!(existing)

            if existing.reload.status == "pending"
              return render json: {
                error: "A pending invitation already exists for this email."
              }, status: :conflict
            end
          end

          return invitation_rate_limited unless invitation_creation_allowed?(email)

          raw_token = SecureRandom.urlsafe_base64(32)
          invitation = nil

          ActiveRecord::Base.transaction do
            @vendor_business.with_lock do
              @actor_membership.reload
              return render_forbidden unless manager? && (role != "manager" || owner?)
              return render_forbidden unless %w[pending verified].include?(@vendor_business.status)

              invitation = @vendor_business.vendor_team_invitations.create!(
                invited_by: current_user,
                email: email,
                role: role,
                token_digest: Digest::SHA256.hexdigest(raw_token),
                status: "pending",
                expires_at: 7.days.from_now
              )

              VendorTeamActivityEvent.record!(
                vendor_business: @vendor_business,
                actor: current_user,
                event_type: "invitation_sent",
                subject: invitation,
                metadata: { email: email, role: role }
              )
            end
          end

          enqueue_delivery!(invitation, raw_token)

          render json: {
            data: serialize(invitation)
          }, status: :created
        rescue ActiveRecord::RecordInvalid => error
          render json: {
            errors: error.record.errors.full_messages
          }, status: :unprocessable_entity
        rescue ActionController::ParameterMissing => error
          render json: {
            error: error.message
          }, status: :unprocessable_entity
        rescue ActiveJob::EnqueueError => error
          Rails.logger.error(
            "Vendor team invitation enqueue failed: #{error.class}: #{error.message}"
          )

          invitation&.update(status: "revoked") if invitation&.persisted?

          render json: {
            error: "The invitation could not be delivered. Please try again."
          }, status: :bad_gateway
        end

        def resend
          return render_forbidden unless manager?

          invitation = scoped_invitation
          return unless invitation

          return email_not_configured unless email_delivery_configured?
          return invitation_rate_limited unless invitation_resend_allowed?(invitation)

          raw_token = SecureRandom.urlsafe_base64(32)

          @vendor_business.with_lock do
            @actor_membership.reload
            return render_forbidden unless manager?

            invitation.lock!
            expire_if_due!(invitation)

            return invitation_not_pending unless invitation.status == "pending"

            invitation.update!(
              token_digest: Digest::SHA256.hexdigest(raw_token),
              expires_at: 7.days.from_now
            )

            VendorTeamActivityEvent.record!(
              vendor_business: @vendor_business,
              actor: current_user,
              event_type: "invitation_resent",
              subject: invitation,
              metadata: { email: invitation.email, role: invitation.role }
            )
          end

          enqueue_delivery!(invitation, raw_token)

          render json: {
            data: serialize(invitation)
          }
        rescue ActiveRecord::RecordInvalid => error
          render json: {
            errors: error.record.errors.full_messages
          }, status: :unprocessable_entity
        rescue ActiveJob::EnqueueError => error
          Rails.logger.error(
            "Vendor team invitation resend enqueue failed: #{error.class}: #{error.message}"
          )

          render json: {
            error: "The invitation could not be resent. Please try again."
          }, status: :bad_gateway
        end

        def destroy
          return render_forbidden unless manager?

          invitation = scoped_invitation
          return unless invitation

          @vendor_business.with_lock do
            @actor_membership.reload
            return render_forbidden unless manager?

            invitation.lock!
            expire_if_due!(invitation)

            return invitation_not_pending unless invitation.status == "pending"

            invitation.update!(
              status: "revoked",
              revoked_by: current_user,
              revoked_at: Time.current
            )

            VendorTeamActivityEvent.record!(
              vendor_business: @vendor_business,
              actor: current_user,
              event_type: "invitation_revoked",
              subject: invitation,
              metadata: {
                email: invitation.email,
                role: invitation.role
              }
            )
          end

          render json: {
            data: serialize(invitation)
          }
        end

        def accept
          token = params[:token].to_s
          return invalid_invitation if token.blank? || token.length > 256

          token_digest = Digest::SHA256.hexdigest(token)
          invitation_reference = VendorTeamInvitation.find_by(token_digest: token_digest)
          return invalid_invitation unless invitation_reference

          business = invitation_reference.vendor_business
          business.with_lock do
            invitation = business.vendor_team_invitations.lock.find_by(
              id: invitation_reference.id,
              token_digest: token_digest
            )
            return invalid_invitation unless invitation
            return invitation_unavailable unless %w[pending verified].include?(business.status)

            if invitation.expires_at <= Time.current && invitation.status == "pending"
              invitation.update!(
                status: "expired",
                expired_at: Time.current
              )

              return render json: {
                error: "This invitation has expired."
              }, status: :gone
            end

            return invalid_invitation unless invitation.valid_for_acceptance?

            inviter_membership = business.vendor_memberships.active.find_by(
              user_id: invitation.invited_by_id
            )

            unless inviter_authorized_for_invitation?(inviter_membership, invitation.role)
              invitation.update!(
                status: "revoked",
                revoked_at: Time.current
              )
              return invitation_unavailable
            end

            if User.where("LOWER(email) = ?", invitation.email).exists?
              return render json: {
                error: "An account already exists for this email. Sign in and ask the business owner to add your account."
              }, status: :conflict
            end

            attributes = params.require(:user)
            user = User.new(
              email: invitation.email,
              first_name: attributes[:first_name],
              last_name: attributes[:last_name],
              password: attributes[:password],
              password_confirmation: attributes[:password_confirmation],
              email_verified_at: Time.current,
              skip_initial_organization_membership: true
            )

            user.save!

            VendorMemberships::Manage.create!(
              vendor_business: business,
              actor: invitation.invited_by,
              attributes: {
                user: user,
                role: invitation.role,
                status: "active"
              }
            )

            invitation.update!(
              status: "accepted",
              accepted_user: user,
              accepted_at: Time.current
            )

            VendorTeamActivityEvent.record!(
              vendor_business: business,
              actor: user,
              event_type: "invitation_accepted",
              subject: invitation,
              metadata: {
                email: user.email,
                role: invitation.role
              }
            )

            render json: {
              message: "Your vendor team account is ready. You can now sign in.",
              email: user.email
            }, status: :created
          end
        rescue ActiveRecord::RecordInvalid => error
          render json: {
            errors: error.record.errors.full_messages
          }, status: :unprocessable_entity
        rescue ActionController::ParameterMissing => error
          render json: {
            error: error.message
          }, status: :unprocessable_entity
        end

        private

        def owner?
          @actor_membership&.active? && @actor_membership.role == "owner"
        end

        def manager?
          @actor_membership&.active? && %w[owner manager].include?(@actor_membership.role)
        end

        def inviter_authorized_for_invitation?(membership, role)
          return false unless membership&.active?

          case role
          when "manager"
            membership.role == "owner"
          when "staff"
            %w[owner manager].include?(membership.role)
          else
            false
          end
        end

        def invitation_unavailable
          render json: {
            error: "This invitation is no longer available."
          }, status: :gone
        end

        def scoped_invitation
          invitation = @vendor_business.vendor_team_invitations.find_by(id: params[:id])
          return invitation if invitation

          render json: {
            error: "Invitation not found."
          }, status: :not_found

          nil
        end

        def enqueue_delivery!(invitation, raw_token)
          DeliverVendorTeamInvitationJob.perform_later(
            invitation.id,
            VendorTeamInvitationTokenEncryptor.encrypt(raw_token)
          )
        end

        def invitation_creation_allowed?(email)
          vendor_allowed = PasswordResetRateLimiter.allowed?(
            scope: "vendor_invitation_business",
            value: @vendor_business.id,
            limit: 10,
            period: 1.hour
          )

          email_allowed = PasswordResetRateLimiter.allowed?(
            scope: "vendor_invitation_email",
            value: "#{@vendor_business.id}:#{email}",
            limit: 3,
            period: 1.hour
          )

          vendor_allowed && email_allowed
        end

        def invitation_resend_allowed?(invitation)
          PasswordResetRateLimiter.allowed?(
            scope: "vendor_invitation_resend",
            value: "#{@vendor_business.id}:#{invitation.id}",
            limit: 3,
            period: 1.hour
          )
        end

        def invitation_rate_limited
          response.set_header("Retry-After", "3600")

          render json: {
            error: "Too many invitation emails have been requested. Please try again later.",
            code: "rate_limited"
          }, status: :too_many_requests
        end

        def expire_if_due!(invitation)
          invitation.with_lock do
            if invitation.status == "pending" &&
               invitation.expires_at <= Time.current
              invitation.update!(
                status: "expired",
                expired_at: Time.current
              )
            end
          end
        end

        def serialize(invitation)
          {
            id: invitation.id,
            email: invitation.email,
            role: invitation.role,
            status: invitation.status,
            created_at: invitation.created_at,
            expires_at: invitation.expires_at
          }
        end

        def email_delivery_configured?
          !Rails.env.production? || ENV["RESEND_API_KEY"].present?
        end

        def email_not_configured
          render json: {
            error: "Email delivery is not configured."
          }, status: :service_unavailable
        end

        def invalid_email
          render json: {
            error: "Enter a valid email address."
          }, status: :unprocessable_entity
        end

        def invalid_role
          render json: {
            error: "Invalid invitation role."
          }, status: :unprocessable_entity
        end

        def existing_account
          render json: {
            error: "An account already exists for this email. Add the user through direct team access."
          }, status: :conflict
        end

        def invitation_not_pending
          render json: {
            error: "This invitation is no longer pending."
          }, status: :conflict
        end

        def invalid_invitation
          render json: {
            error: "This invitation is invalid or is no longer available."
          }, status: :not_found
        end

        def render_forbidden
          render json: {
            error: "Not authorized"
          }, status: :forbidden
        end
      end
    end
  end
end
