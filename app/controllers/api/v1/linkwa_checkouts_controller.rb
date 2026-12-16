module Api
  module V1
    class LinkwaCheckoutsController < ApplicationController
      before_action :require_management_workspace!
      before_action :require_organization_administrator!

      def create
        subscription = current_organization.organization_subscription
        return render json: { error: "Start a subscription trial before purchasing." },
          status: :conflict unless subscription

        plan_code = params[:plan_code].presence || subscription.plan_code
        interval = params[:billing_interval].presence || subscription.billing_interval

        plan = OrganizationSubscription::PLAN_CATALOG[plan_code]
        return render json: { error: "Invalid subscription plan." },
          status: :unprocessable_entity unless plan && plan_code != "enterprise"

        return render json: { error: "Invalid billing interval." },
          status: :unprocessable_entity unless OrganizationSubscription::BILLING_INTERVALS.include?(interval)

        amount_cents = plan.fetch(interval == "annual" ? :annual_cents : :monthly_cents)
        return render json: { error: "This plan is not available for online checkout." },
          status: :unprocessable_entity unless amount_cents&.positive?

        reservation = nil
        existing_checkout = nil

        subscription.with_lock do
          subscription.linkwa_checkouts.open.each do |checkout|
            next unless checkout.expired?

            checkout.update!(
              status: "expired",
              failure_reason: "Checkout expired"
            )
          end

          existing_checkout = subscription.linkwa_checkouts.open.recent.first

          unless existing_checkout
            reservation = subscription.linkwa_checkouts.create!(
              plan_code: plan_code,
              billing_interval: interval,
              amount_cents: amount_cents,
              currency: "USD",
              status: "creating",
              expires_at: LinkwaCheckout::EXPIRY_WINDOW.from_now
            )
          end
        end

        if existing_checkout
          return render json: {
            error: "A checkout is already in progress.",
            checkout_url: existing_checkout.checkout_url,
            checkout_id: existing_checkout.id,
            status: existing_checkout.status
          }, status: :conflict
        end

        frontend_url = ENV["FRONTEND_URL"].presence || "https://property-platform.vercel.app"
        return_url = "#{frontend_url.chomp("/")}/?billing=return&checkout_id=#{reservation.id}"

        result = Linkwa::Client.new.create_payment_link(
          amount_cents: reservation.amount_cents,
          plan_name: "PropaKeep #{plan_code.titleize} #{interval.titleize}",
          description: "#{interval.titleize} subscription for PropaKeep",
          return_url: return_url
        )

        product = result.fetch("product")
        external_id = product.fetch("external_payment_link_id")
        checkout_url = product.fetch("checkout_url")

        reservation.update!(
          status: "pending",
          external_payment_link_id: external_id,
          checkout_url: checkout_url,
          provider_response: result,
          provider_created_at: Time.current
        )

        render json: {
          checkout_url: checkout_url,
          checkout_id: reservation.id,
          external_payment_link_id: external_id,
          amount_cents: reservation.amount_cents,
          currency: reservation.currency,
          status: reservation.status
        }, status: :created
      rescue ActiveRecord::RecordNotUnique
        render json: { error: "A checkout is already being created. Please try again shortly." },
          status: :conflict
      rescue Linkwa::Client::Error => error
        reservation&.update(status: "failed", failure_reason: error.message)
        Rails.logger.error("Linkwa checkout creation failed: #{error.message}")
        render json: { error: "Unable to start checkout with Linkwa. Please try again." },
          status: :bad_gateway
      rescue KeyError => error
        reservation&.update(status: "failed", failure_reason: "Incomplete Linkwa response: #{error.message}")
        render json: { error: "Linkwa returned an incomplete payment-link response." },
          status: :bad_gateway
      end

      private

      def require_organization_administrator!
        return if Current.membership&.administrator?

        render json: { error: "Organisation administrator access required" },
          status: :forbidden
      end
    end
  end
end
