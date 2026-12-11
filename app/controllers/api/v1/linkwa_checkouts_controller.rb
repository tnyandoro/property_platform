module Api
  module V1
    class LinkwaCheckoutsController < ApplicationController
      before_action :require_organization_administrator!

      def create
        subscription = current_organization.organization_subscription
        return render json: { error: "Start a subscription trial before purchasing." }, status: :conflict unless subscription

        plan_code = params[:plan_code].presence || subscription.plan_code
        interval = params[:billing_interval].presence || subscription.billing_interval
        plan = OrganizationSubscription::PLAN_CATALOG[plan_code]
        return render json: { error: "Invalid subscription plan." }, status: :unprocessable_entity unless plan
        return render json: { error: "Enterprise plans require a sales agreement." }, status: :unprocessable_entity if plan_code == "enterprise"
        return render json: { error: "Invalid billing interval." }, status: :unprocessable_entity unless OrganizationSubscription::BILLING_INTERVALS.include?(interval)

        amount_cents = plan.fetch(interval == "annual" ? :annual_cents : :monthly_cents)
        return render json: { error: "This plan is not available for online checkout." }, status: :unprocessable_entity unless amount_cents&.positive?

        frontend_url = ENV["FRONTEND_URL"].presence || "https://property-platform.vercel.app"
        return_url = "#{frontend_url.chomp("/")}/?billing=return"

        result = Linkwa::Client.new.create_payment_link(
          amount_cents: amount_cents,
          plan_name: "PropaKeep #{plan_code.titleize} #{interval.titleize}",
          description: "#{interval.titleize} subscription for PropaKeep",
          return_url: return_url
        )
        product = result.fetch("product")
        external_id = product.fetch("external_payment_link_id")
        checkout_url = product.fetch("checkout_url")

        subscription.with_lock do
          subscription.update!(
            plan_code: plan_code,
            billing_interval: interval,
            currency: "USD",
            price_cents: amount_cents,
            payment_provider: "linkwa",
            provider_payment_link_id: external_id,
            checkout_url: checkout_url
          )
        end

        render json: {
          checkout_url: checkout_url,
          external_payment_link_id: external_id,
          amount_cents: amount_cents,
          currency: "USD"
        }, status: :created
      rescue Linkwa::Client::Error => error
        Rails.logger.error("Linkwa checkout creation failed: #{error.message}")
        render json: { error: "Unable to start checkout with Linkwa. Please try again." }, status: :bad_gateway
      rescue KeyError
        render json: { error: "Linkwa returned an incomplete payment-link response." }, status: :bad_gateway
      end

      private

      def require_organization_administrator!
        return if Current.membership&.administrator?

        render json: { error: "Organisation administrator access required" }, status: :forbidden
      end
    end
  end
end
