class VendorTeamAuditRecorder
  def self.record!(business:, actor:, event_type:, subject_email: nil, subject_role: nil, details: {})
    VendorTeamAuditEvent.create!(
      vendor_business: business,
      actor: actor,
      event_type: event_type,
      subject_email: subject_email,
      subject_role: subject_role,
      details: details,
      occurred_at: Time.current
    )
  end
end
