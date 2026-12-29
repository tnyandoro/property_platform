class VendorTeamInvitation < ApplicationRecord
  include VendorBusinessActivityGuard
  STATUSES = %w[pending accepted revoked expired].freeze
  ROLES = %w[manager staff].freeze

  belongs_to :vendor_business
  belongs_to :invited_by, class_name: "User"
  belongs_to :accepted_user, class_name: "User", optional: true
  belongs_to :revoked_by, class_name: "User", optional: true

  before_validation { self.email = email.to_s.strip.downcase }

  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :token_digest, presence: true, format: { with: /\A[0-9a-f]{64}\z/ }
  validates :role, inclusion: { in: ROLES }
  validates :status, inclusion: { in: STATUSES }
  validates :expires_at, presence: true
  validates :email, uniqueness: { scope: :vendor_business_id, conditions: -> { where(status: "pending") } }, if: -> { status == "pending" }

  def valid_for_acceptance?(at: Time.current)
    status == "pending" && expires_at.present? && expires_at > at
  end
end
