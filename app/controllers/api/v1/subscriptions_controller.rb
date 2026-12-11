module Api
  module V1
    class SubscriptionsController < ApplicationController
      before_action :require_management_workspace!
      before_action :require_organization_administrator!, only: :start_trial

      def show
        subscription = current_organization.organization_subscription
        return render json: { subscription: nil }, status: :ok unless subscription

        render json: { subscription: subscription_payload(subscription) }, status: :ok
      end

      def start_trial
        existing = current_organization.organization_subscription
        if existing
          return render json: {
            error: "This organisation already has a subscription or has used its trial."
          }, status: :conflict
        end

        subscription = OrganizationSubscription.start_trial!(
          organization: current_organization,
          plan_code: params.require(:plan_code)
        )

        render json: { subscription: subscription_payload(subscription) }, status: :created
      rescue ActionController::ParameterMissing => error
        render json: { error: error.message }, status: :bad_request
      rescue ArgumentError => error
        render json: { error: error.message }, status: :unprocessable_entity
      rescue ActiveRecord::RecordNotUnique
        render json: { error: "A subscription already exists for this organisation." }, status: :conflict
      end

      private

      def require_organization_administrator!
        return if Current.membership&.administrator?

        render json: { error: "Organisation administrator access required" }, status: :forbidden
      end

      def subscription_payload(subscription)
        {
          id: subscription.id,
          plan_code: subscription.plan_code,
          status: subscription.status,
          billing_interval: subscription.billing_interval,
          currency: subscription.currency,
          price_cents: subscription.price_cents,
          trial_started_at: subscription.trial_started_at,
          trial_ends_at: subscription.trial_ends_at,
          trial_expired: subscription.trial_expired?,
          access_granted: subscription.access_granted?,
          active_units: subscription.active_unit_count,
          unit_limit: subscription.unit_limit,
          units_remaining: subscription.units_remaining,
          grace_period_ends_at: subscription.grace_period_ends_at,
          current_period_starts_at: subscription.current_period_starts_at,
          current_period_ends_at: subscription.current_period_ends_at,
          payment_provider: subscription.payment_provider,
          can_manage_billing: Current.membership&.administrator? || false,
          payments: subscription.linkwa_payments.order(created_at: :desc).limit(10).map do |payment|
            {
              reference: payment.payment_reference,
              receipt_id: payment.receipt_id,
              amount_cents: payment.amount_cents,
              currency: payment.currency,
              status: payment.status,
              paid_at: payment.paid_at,
              created_at: payment.created_at
            }
          end
        }
      end
    end
  end
end