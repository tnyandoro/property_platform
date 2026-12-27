class VendorTeamActivityEvent < ApplicationRecord
  belongs_to :vendor_business
  belongs_to :actor, class_name: "User", optional: true

  EVENT_TYPES = %w[
    member_added member_reactivated member_role_changed member_access_revoked
    invitation_sent invitation_resent invitation_revoked invitation_accepted invitation_expired
  ].freeze

  validates :event_type, inclusion: { in: EVENT_TYPES }
  validates :subject_type, inclusion: { in: %w[VendorMembership VendorTeamInvitation] }
  validates :subject_id, :occurred_at, presence: true
  validates :metadata, presence: true

  scope :recent, -> { order(occurred_at: :desc, id: :desc) }

  def self.record!(vendor_business:, actor:, event_type:, subject:, metadata: {})
    create!(
      vendor_business: vendor_business,
      actor: actor,
      event_type: event_type,
      subject_type: subject.class.name,
      subject_id: subject.id,
      metadata: metadata,
      occurred_at: Time.current
    )
  end
end
