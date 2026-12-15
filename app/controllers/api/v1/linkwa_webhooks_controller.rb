module Api
  module V1
    class LinkwaWebhooksController < ActionController::API
      def create
        raw_body = request.raw_post
        return head :unauthorized unless valid_signature?(raw_body)

        event = JSON.parse(raw_body)
        return head :ok unless event["event"] == "payment.completed"

        required = %w[external_payment_link_id reference amount currency payment_date_time]
        return head :unprocessable_entity unless required.all? { |key| event[key].present? }
        return head :unprocessable_entity unless event["status"] == "PAID"

        checkout = LinkwaCheckout.find_by(
          external_payment_link_id: event["external_payment_link_id"]
        )

        if checkout
          process_checkout_payment!(checkout, event)
        else
          subscription = OrganizationSubscription.find_by(
            provider_payment_link_id: event["external_payment_link_id"],
            payment_provider: "linkwa"
          )
          return head :service_unavailable unless subscription

          process_legacy_payment!(subscription, event)
        end

        head :ok
      rescue JSON::ParserError
        head :bad_request
      rescue ActiveRecord::RecordNotUnique
        head :ok
      rescue ArgumentError, TypeError => error
        Rails.logger.error("Invalid Linkwa payment data: #{error.message}")
        head :unprocessable_entity
      rescue StandardError => error
        Rails.logger.error("Linkwa webhook processing failed: #{error.class}: #{error.message}")
        head :service_unavailable
      end

      private

      def valid_signature?(raw_body)
        secret = ENV["LINKWA_WEBHOOK_SECRET"].to_s
        received = request.headers["X-Linkwa-Signature"].to_s
        return false if secret.blank? || received.blank? || !received.match?(/\A[0-9a-f]{64}\z/i)

        expected = OpenSSL::HMAC.hexdigest("SHA256", secret, raw_body)
        ActiveSupport::SecurityUtils.secure_compare(expected, received.downcase)
      end

      def payment_attributes(event)
        amount = BigDecimal(event.fetch("amount").to_s)
        amount_cents = (amount * 100).round(0).to_i
        raise ArgumentError, "Payment amount must be positive" unless amount_cents.positive?

        {
          payment_reference: event.fetch("reference").to_s,
          external_payment_link_id: event.fetch("external_payment_link_id").to_s,
          receipt_id: event["receipt_id"],
          amount_cents: amount_cents,
          currency: event.fetch("currency").to_s.upcase,
          paid_at: Time.iso8601(event.fetch("payment_date_time")),
          payload: event
        }
      end

      def process_checkout_payment!(checkout, event)
        attributes = payment_attributes(event)
        subscription = checkout.organization_subscription

        subscription.with_lock do
          checkout.lock!

          existing = LinkwaPayment.find_by(
            payment_reference: attributes[:payment_reference]
          )

          if existing
            exact_duplicate =
              existing.linkwa_checkout_id == checkout.id &&
              existing.organization_subscription_id == subscription.id &&
              existing.external_payment_link_id == attributes[:external_payment_link_id] &&
              existing.amount_cents == attributes[:amount_cents] &&
              existing.currency == attributes[:currency] &&
              existing.status == "paid"

            unless exact_duplicate
              Rails.logger.error(
                "Linkwa payment reference collision: #{attributes[:payment_reference]}"
              )
            end

            next
          end

          valid_payment =
            checkout.status == "pending" &&
            attributes[:amount_cents] == checkout.amount_cents &&
            attributes[:currency] == checkout.currency

          LinkwaPayment.create!(
            organization_subscription: subscription,
            linkwa_checkout: checkout,
            payment_reference: attributes[:payment_reference],
            external_payment_link_id: attributes[:external_payment_link_id],
            receipt_id: attributes[:receipt_id],
            amount_cents: attributes[:amount_cents],
            currency: attributes[:currency],
            paid_at: attributes[:paid_at],
            status: valid_payment ? "paid" : "review",
            payload: attributes[:payload]
          )

          unless valid_payment
            unless checkout.status == "paid"
              checkout.update!(
                status: "review",
                failure_reason: "Payment requires manual verification"
              )
            end
            next
          end

          checkout.update!(
            status: "paid",
            paid_at: attributes[:paid_at],
            completed_at: Time.current
          )

          subscription.update!(
            plan_code: checkout.plan_code,
            billing_interval: checkout.billing_interval,
            currency: checkout.currency,
            price_cents: checkout.amount_cents,
            payment_provider: "linkwa",
            provider_payment_link_id: checkout.external_payment_link_id,
            provider_subscription_reference: attributes[:payment_reference],
            status: "active",
            current_period_starts_at: attributes[:paid_at],
            current_period_ends_at: interval_end(
              attributes[:paid_at],
              checkout.billing_interval
            ),
            trial_started_at: nil,
            trial_ends_at: nil,
            grace_period_ends_at: nil,
            checkout_url: nil
          )
        end
      end

      def process_legacy_payment!(subscription, event)
        attributes = payment_attributes(event)

        subscription.with_lock do
          existing = LinkwaPayment.find_by(
            payment_reference: attributes[:payment_reference]
          )
          next if existing

          valid_payment =
            attributes[:amount_cents] == subscription.price_cents &&
            attributes[:currency] == subscription.currency

          LinkwaPayment.create!(
            organization_subscription: subscription,
            payment_reference: attributes[:payment_reference],
            external_payment_link_id: attributes[:external_payment_link_id],
            receipt_id: attributes[:receipt_id],
            amount_cents: attributes[:amount_cents],
            currency: attributes[:currency],
            paid_at: attributes[:paid_at],
            status: valid_payment ? "paid" : "review",
            payload: attributes[:payload]
          )

          next unless valid_payment

          subscription.update!(
            status: "active",
            current_period_starts_at: attributes[:paid_at],
            current_period_ends_at: interval_end(
              attributes[:paid_at],
              subscription.billing_interval
            ),
            trial_started_at: nil,
            trial_ends_at: nil,
            grace_period_ends_at: nil,
            provider_subscription_reference: attributes[:payment_reference],
            checkout_url: nil
          )
        end
      end

      def interval_end(started_at, interval)
        interval == "annual" ? started_at + 1.year : started_at + 1.month
      end
    end
  end
end
