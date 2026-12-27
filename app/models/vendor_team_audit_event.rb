class VendorTeamAuditEvent < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :actor, class_name: "User", optional: true

  EVENT_TYPES = %w[
    member_added member_restored member_role_changed member_access_revoked
    invitation_sent invitation_resent invitation_revoked invitation_accepted
  ].freeze

  validates :event_type, inclusion: { in: EVENT_TYPES }
  validates :occurred_at, presence: true
  validates :details, presence: true
end
