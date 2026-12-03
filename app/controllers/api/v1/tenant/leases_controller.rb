module Api
  module V1
    module Tenant
      class LeasesController < BaseController
        def index
          render json: eligible_leases.includes(:property, :unit, :documents).map { |lease| lease_payload(lease) }
        end

        def show
          lease = eligible_leases.includes(:property, :unit, :documents).find(params[:lease_id])
          render json: lease_payload(lease)
        end

        private

        def lease_payload(lease)
          {
            id: lease.id,
            status: lease.status,
            start_date: lease.start_date,
            end_date: lease.end_date,
            lease_type: lease.lease_type,
            agreed_rent: { amount: lease.monthly_rent, currency: lease.rent_currency },
            deposit_amount: lease.deposit_amount,
            notice_period_days: lease.notice_period_days,
            terms_summary: lease.terms_summary,
            property: { id: lease.property_id, name: lease.property.name },
            unit: { id: lease.unit_id, unit_number: lease.unit.unit_number, name: lease.unit.name },
            shared_documents: lease.documents.where(visibility: "tenant_visible").map { |document|
              { id: document.id, title: document.title, document_type: document.document_type }
            }
          }
        end
      end
    end
  end
end
