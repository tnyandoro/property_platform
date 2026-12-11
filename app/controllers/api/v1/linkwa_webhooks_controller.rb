module Api
  module V1
    class LinkwaWebhooksController < ActionController::API
      class PaymentMismatch < StandardError; end

      def create
        raw_body = request.raw_post
        return head :unauthorized unless valid_signature?(raw_body)

        event = JSON.parse(raw_body)
        return head :ok unless event["event"] == "payment.completed"

        unless event["status"] == "PAID" &&
               event["external_payment_link_id"].present? &&
               event["reference"].present? &&
               event["amount"].present? &&
               event["currency"].present?
          return head :unprocessable_entity
        end

        subscription = OrganizationSubscription.find_by(
          provider_payment_link_id: event["external_payment_link_id"],
          payment_provider: "linkwa"
        )
        return head :service_unavailable unless subscription

        process_payment!(subscription, event)
        head :ok
      rescue JSON::ParserError
        head :bad_request
      rescue ActiveRecord::RecordNotUnique
        head :ok
      rescue PaymentMismatch => error
        Rails.logger.error("Linkwa payment requires manual review: #{error.message}")
        head :service_unavailable
      rescue StandardError => error
        Rails.logger.error("Linkwa webhook processing failed: #{error.class}: #{error.message}")
        head :service_unavailable
      end

      private

      def valid_signature?(raw_body)
        secret = ENV["LINKWA_WEBHOOK_SECRET"].to_s
        received = request.headers["X-Linkwa-Signature"].to_s
        return false if secret.blank? || received.blank? || !received.match?(/\\A[0-9a-f]{64}\\z/i)

        expected = OpenSSL::HMAC.hexdigest("SHA256", secret, raw_body)
        ActiveSupport::SecurityUtils.secure_compare(expected, received.downcase)
      end

      def process_payment!(subscription, event)
        amount = BigDecimal(event.fetch("amount").to_s)
        amount_cents = (amount * 100).round(0).to_i
        paid_at = Time.iso8601(event.fetch("payment_date_time"))
        reference = event.fetch("reference").to_s

        subscription.with_lock do
          payment = LinkwaPayment.find_or_initialize_by(payment_reference: reference)
          if payment.persisted? && payment.status == "paid"
            next
          end

          expected_cents = subscription.price_cents
          unless amount_cents == expected_cents &&
                 event.fetch("currency").to_s.upcase == subscription.currency
            payment.assign_attributes(
              organization_subscription: subscription,
              external_payment_link_id: event.fetch("external_payment_link_id"),
              receipt_id: event["receipt_id"],
              amount_cents: [amount_cents, 1].max,
              currency: event.fetch("currency").to_s.upcase,
              status: "review",
              payload: event
            )
            payment.save!
            raise PaymentMismatch, "Signed Linkwa payment does not match the expected subscription amount or currency"
          end

          payment.assign_attributes(
            organization_subscription: subscription,
            external_payment_link_id: event.fetch("external_payment_link_id"),
            receipt_id: event["receipt_id"],
            amount_cents: amount_cents,
            currency: event.fetch("currency").to_s.upcase,
            status: "paid",
            paid_at: paid_at,
            payload: event
          )
          payment.save!

          period_end = interval_end(paid_at, subscription.billing_interval)
          subscription.update!(
            status: "active",
            current_period_starts_at: paid_at,
            current_period_ends_at: period_end,
            trial_started_at: nil,
            trial_ends_at: nil,
            grace_period_ends_at: nil,
            provider_subscription_reference: reference,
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