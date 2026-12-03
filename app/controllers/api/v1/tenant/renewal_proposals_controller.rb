module Api
  module V1
    module Tenant
      class RenewalProposalsController < BaseController
        def index
          proposals = LeaseRenewalProposal.joins(:lease)
            .includes(:lease, :document)
            .where(
              organization_id: current_organization.id,
              leases: { tenant_id: @tenant_profile.party_id },
              status: %w[offered accepted rejected]
            )
            .order(created_at: :desc)

          render json: proposals.map { |proposal| proposal_payload(proposal) }
        end

        def accept
          respond_to_proposal("accepted")
        end

        def reject
          respond_to_proposal("rejected")
        end

        private

        def respond_to_proposal(status)
          proposal = tenant_proposals.find(params[:proposal_id])
          return render json: { error: "This renewal proposal cannot be changed." }, status: :conflict unless proposal.status == "offered"
          return render json: { error: "This renewal proposal has expired." }, status: :gone if proposal.expires_at <= Time.current

          proposal.with_lock do
            if status == "accepted"
              successor = Lease.create!(
                organization: proposal.organization,
                property: proposal.lease.property,
                unit: proposal.lease.unit,
                tenant: proposal.lease.tenant,
                previous_lease: proposal.lease,
                status: "active",
                lease_type: proposal.lease.lease_type,
                start_date: proposal.proposed_start_date,
                end_date: proposal.proposed_end_date,
                monthly_rent: proposal.proposed_monthly_rent,
                rent_currency: proposal.rent_currency,
                deposit_amount: proposal.lease.deposit_amount,
                notice_period_days: proposal.lease.notice_period_days,
                terms_summary: proposal.proposed_terms
              )
              proposal.update!(
                status: "accepted",
                responded_by: current_user,
                responded_at: Time.current,
                resulting_lease: successor,
                response_notes: params.dig(:renewal, :response_notes)
              )
            else
              proposal.update!(
                status: "rejected",
                responded_by: current_user,
                responded_at: Time.current,
                response_notes: params.dig(:renewal, :response_notes)
              )
            end
          end

          render json: proposal_payload(proposal.reload)
        rescue ActiveRecord::RecordInvalid => error
          render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
        end

        def tenant_proposals
          LeaseRenewalProposal.joins(:lease).where(
            organization_id: current_organization.id,
            leases: { tenant_id: @tenant_profile.party_id }
          )
        end

        def proposal_payload(proposal)
          {
            id: proposal.id,
            lease_id: proposal.lease_id,
            status: proposal.status,
            proposed_start_date: proposal.proposed_start_date,
            proposed_end_date: proposal.proposed_end_date,
            proposed_rent: { amount: proposal.proposed_monthly_rent, currency: proposal.rent_currency },
            expires_at: proposal.expires_at,
            resulting_lease_id: proposal.resulting_lease_id
          }
        end
      end
    end
  end
end
