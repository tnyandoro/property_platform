module Api
  module V1
    class SubscriptionsController < ApplicationController
      before_action :require_management_workspace!
      before_action :require_organization_administrator!, only: %i[start_trial linkwa_verify]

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

      def linkwa_verify
        subscription = current_organization.organization_subscription
        return render json: { error: "Subscription not found." }, status: :not_found unless subscription

        checkout = subscription.linkwa_checkouts.find_by(id: params[:checkout_id])
        return render json: { error: "Checkout not found." }, status: :not_found unless checkout

        short_url = params[:short_url].to_s
        payment_reference = params[:payment_reference].to_s

        if short_url.blank? || payment_reference.blank?
          return render json: { error: "Payment details are incomplete." },
            status: :unprocessable_entity
        end

        expected_short_url = URI.parse(checkout.checkout_url).path.split("/").last
        unless short_url == expected_short_url
          return render json: { error: "Payment does not match this checkout." },
            status: :unprocessable_entity
        end

        result = Linkwa::Client.new.payment_status(
          short_url: short_url,
          payment_reference: payment_reference
        )

        unless result["status"] == "PAID"
          return render json: { status: "pending" }, status: :ok
        end

        required = %w[payment_reference currency_code short_url amount payment_date_time]
        unless required.all? { |key| result[key].present? } &&
            result["payment_reference"] == payment_reference &&
            result["short_url"] == short_url
          return render json: { error: "Linkwa returned incomplete or mismatched payment details." },
            status: :unprocessable_entity
        end

        amount = BigDecimal(result.fetch("amount").to_s)
        amount_in_cents = amount * 100
        unless amount.positive? && amount_in_cents.frac.zero?
          return render json: { error: "Linkwa returned an invalid payment amount." },
            status: :unprocessable_entity
        end

        paid_at = Time.iso8601(result.fetch("payment_date_time"))

        outcome = Linkwa::CheckoutPaymentProcessor.call(
          checkout: checkout,
          payment_reference: payment_reference,
          amount_cents: amount_in_cents.to_i,
          currency: result.fetch("currency_code").to_s.upcase,
          paid_at: paid_at,
          payload: result,
          external_payment_link_id: checkout.external_payment_link_id
        )

        case outcome
        when :review
          render json: { status: "manual_review" }, status: :ok
        when :paid
          render json: { status: "verified" }, status: :ok
        when :duplicate
          existing = LinkwaPayment.find_by(payment_reference: payment_reference)

          exact_paid_duplicate =
            existing &&
            existing.linkwa_checkout_id == checkout.id &&
            existing.organization_subscription_id == subscription.id &&
            existing.external_payment_link_id == checkout.external_payment_link_id &&
            existing.amount_cents == amount_in_cents.to_i &&
            existing.currency == result.fetch("currency_code").to_s.upcase &&
            existing.status == "paid"

          if exact_paid_duplicate
            render json: { status: "verified" }, status: :ok
          else
            render json: { status: "manual_review" }, status: :ok
          end
        else
          render json: { status: "manual_review" }, status: :ok
        end
      rescue Linkwa::Client::Error => error
        Rails.logger.error("Linkwa payment verification failed: #{error.message}")
        render json: { error: "Unable to verify payment with Linkwa. Please try again." },
          status: :bad_gateway
      rescue ArgumentError, TypeError, URI::InvalidURIError, KeyError => error
        Rails.logger.error("Invalid Linkwa verification response: #{error.message}")
        render json: { error: "Linkwa returned invalid payment details." },
          status: :unprocessable_entity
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