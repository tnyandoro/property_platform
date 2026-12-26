module Api
  module V1
    module Marketplace
      class VendorQuotesController < Api::V1::ApplicationController
        skip_before_action :require_management_workspace!
        skip_before_action :authenticate_user!, only: %i[show_response decide]

        before_action :set_vendor_membership, only: %i[index create update send_quote withdraw_quote]
        before_action :set_quote, only: %i[update send_quote withdraw_quote]
        before_action :set_customer_quote, only: %i[show_response decide]

        def index
          enquiry = @vendor_membership.vendor_business.vendor_enquiries.find(params[:vendor_enquiry_id])
          quotes = enquiry.vendor_quotes.includes(:currency, :vendor_membership).recent
          render json: { data: quotes.map { |quote| serialize_quote(quote) } }
        end

        def create
          return render_forbidden unless manager?

          enquiry = @vendor_membership.vendor_business.vendor_enquiries.find(params[:vendor_enquiry_id])
          quote = enquiry.vendor_quotes.new(quote_params.merge(vendor_membership: @vendor_membership))
          if quote.save
            render json: { data: serialize_quote(quote) }, status: :created
          else
            render json: { errors: quote.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def update
          return render_forbidden unless manager?
          return render_conflict unless @quote.draft?

          if @quote.update(quote_params)
            render json: { data: serialize_quote(@quote) }
          else
            render json: { errors: @quote.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def send_quote
          return render_forbidden unless manager?
          return render_conflict unless @quote.draft?

          @quote.send_to_customer!
          render json: { data: serialize_quote(@quote) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages.presence || [ error.message ] },
                 status: :unprocessable_entity
        end

        def withdraw_quote
          return render_forbidden unless manager?
          return render_conflict unless @quote.status == "sent"

          @quote.withdraw!
          render json: { data: serialize_quote(@quote) }
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages.presence || [ error.message ] },
                 status: :unprocessable_entity
        end

        def show_response
          return render_forbidden unless customer_can_decide?

          render json: { data: serialize_quote(@quote) }
        end

        def decide
          return render_forbidden unless customer_can_decide?

          decision = params.require(:decision).to_s
          @quote.decide!(decision: decision, note: params[:response_note])
          render json: { data: serialize_quote(@quote) }
        rescue ArgumentError => error
          render json: { error: error.message }, status: :unprocessable_entity
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages.presence || [ error.message ] },
                 status: :unprocessable_entity
        end

        private

        def set_vendor_membership
          return render json: { error: "Authentication required" }, status: :unauthorized unless current_user

          @vendor_membership = current_user.vendor_memberships.active.includes(:vendor_business)
            .find_by(vendor_business_id: params[:vendor_business_id])
          return if @vendor_membership

          render_forbidden
        end

        def set_quote
          @quote = @vendor_membership.vendor_business.vendor_quotes.find(params[:id])
        end

        def set_customer_quote
          @quote = VendorQuote.includes(:vendor_enquiry, :currency).find(params[:id])
        end

        def customer_can_decide?
          return false unless @quote.status == "sent"
          return true if current_user && @quote.vendor_enquiry.user_id == current_user.id
          return false if (params[:response_token] || params[:token]).blank?

          payload = Rails.application.message_verifier(:vendor_quote_response).verified(
            params[:response_token] || params[:token], purpose: :vendor_quote_response
          )
          payload && @quote.status == "sent" && (payload["quote_id"] || payload[:quote_id]).to_s == @quote.id.to_s
        rescue ActiveSupport::MessageVerifier::InvalidSignature
          false
        end

        def quote_params
          params.require(:quote).permit(:currency_id, :amount_minor_units, :description, :terms, :expires_at)
        end

        def manager?
          %w[owner manager].include?(@vendor_membership.role)
        end

        def render_forbidden
          render json: { error: "Not authorized" }, status: :forbidden
        end

        def render_conflict
          render json: { error: "Only draft quotes can be changed or sent; only sent quotes can be withdrawn." }, status: :conflict
        end

        def serialize_quote(quote)
          {
            id: quote.id,
            vendor_enquiry_id: quote.vendor_enquiry_id,
            vendor: { id: quote.vendor_enquiry.vendor_business_id, name: quote.vendor_enquiry.vendor_business.business_name },
            enquiry_subject: quote.vendor_enquiry.subject,
            amount_minor_units: quote.amount_minor_units,
            currency: {
              id: quote.currency_id,
              code: quote.currency.code,
              symbol: quote.currency.symbol,
              decimal_places: quote.currency.decimal_places
            },
            description: quote.description,
            terms: quote.terms,
            status: quote.status,
            expires_at: quote.expires_at,
            sent_at: quote.sent_at,
            responded_at: quote.responded_at,
            response_note: quote.response_note,
            created_at: quote.created_at
          }
        end
      end
    end
  end
end
