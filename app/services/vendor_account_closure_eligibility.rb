class VendorAccountClosureEligibility
  def initialize(vendor_business, at: Time.current)
    @vendor_business = vendor_business
    @at = at
  end

  def blockers
    [
      blocker("open_enquiries", open_enquiries_count),
      blocker("unexpired_sent_quotes", unexpired_sent_quotes_count),
      blocker("accepted_quotes_without_work_orders", accepted_quotes_without_work_orders_count),
      blocker("open_work_orders", open_work_orders_count),
      blocker("open_appointments", open_appointments_count),
      blocker("unresolved_organization_relationships", unresolved_relationships_count),
      blocker("unexpired_team_invitations", unexpired_invitations_count)
    ].compact
  end

  private

  def blocker(code, count)
    { code: code, count: count } if count.positive?
  end

  def open_enquiries_count
    @vendor_business.vendor_enquiries.where(status: %w[new in_progress quoted]).count
  end

  def unexpired_sent_quotes_count
    VendorQuote.joins(:vendor_enquiry)
      .where(vendor_enquiries: { vendor_business_id: @vendor_business.id }, status: "sent")
      .where("vendor_quotes.expires_at IS NULL OR vendor_quotes.expires_at > ?", @at)
      .count
  end

  def accepted_quotes_without_work_orders_count
    accepted = VendorQuote.joins(:vendor_enquiry)
      .where(vendor_enquiries: { vendor_business_id: @vendor_business.id }, status: "accepted")
    accepted.where.not(id: VendorWorkOrder.select(:vendor_quote_id)).count
  end

  def open_work_orders_count
    @vendor_business.vendor_work_orders.where(status: %w[scheduled in_progress]).count
  end

  def open_appointments_count
    @vendor_business.vendor_appointments.where(status: %w[requested confirmed]).count
  end

  def unresolved_relationships_count
    @vendor_business.organization_vendor_relationships.where.not(status: "terminated").count
  end

  def unexpired_invitations_count
    @vendor_business.vendor_team_invitations
      .where(status: "pending")
      .where("expires_at > ?", @at)
      .count
  end
end
