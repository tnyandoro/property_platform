module Linkwa
  class CheckoutPaymentProcessor
    def self.call(checkout:, payment_reference:, amount_cents:, currency:,
      paid_at:, payload:, external_payment_link_id:, receipt_id: nil)

      subscription = checkout.organization_subscription

      subscription.with_lock do
        checkout.lock!

        if checkout.open? && checkout.expired?
          checkout.update!(
            status: "expired",
            failure_reason: "Checkout expired"
          )
        end

        checkout_expired = checkout.status == "expired"

        existing = LinkwaPayment.find_by(payment_reference: payment_reference)

        if existing
          exact_duplicate =
            existing.linkwa_checkout_id == checkout.id &&
            existing.organization_subscription_id == subscription.id &&
            existing.external_payment_link_id == external_payment_link_id &&
            existing.amount_cents == amount_cents &&
            existing.currency == currency &&
            existing.status == "paid"

          unless exact_duplicate
            Rails.logger.error(
              "Linkwa payment reference collision: #{payment_reference}"
            )
          end

          next :duplicate
        end

        valid_payment =
          !checkout_expired &&
          checkout.status == "pending" &&
          external_payment_link_id == checkout.external_payment_link_id &&
          amount_cents == checkout.amount_cents &&
          currency == checkout.currency

        LinkwaPayment.create!(
          organization_subscription: subscription,
          linkwa_checkout: checkout,
          payment_reference: payment_reference,
          external_payment_link_id: external_payment_link_id,
          receipt_id: receipt_id,
          amount_cents: amount_cents,
          currency: currency,
          paid_at: paid_at,
          status: valid_payment ? "paid" : "review",
          payload: payload
        )

        unless valid_payment
          unless %w[paid expired].include?(checkout.status)
            checkout.update!(
              status: "review",
              failure_reason: "Payment requires manual verification"
            )
          end

          next :review
        end

        checkout.update!(
          status: "paid",
          paid_at: paid_at,
          completed_at: Time.current
        )

        subscription.update!(
          plan_code: checkout.plan_code,
          billing_interval: checkout.billing_interval,
          currency: checkout.currency,
          price_cents: checkout.amount_cents,
          payment_provider: "linkwa",
          provider_payment_link_id: checkout.external_payment_link_id,
          provider_subscription_reference: payment_reference,
          status: "active",
          current_period_starts_at: paid_at,
          current_period_ends_at: interval_end(paid_at, checkout.billing_interval),
          trial_started_at: nil,
          trial_ends_at: nil,
          grace_period_ends_at: nil,
          checkout_url: nil
        )

        :paid
      end
    end

    def self.interval_end(started_at, interval)
      interval == "annual" ? started_at + 1.year : started_at + 1.month
    end

    private_class_method :interval_end
  end
end
