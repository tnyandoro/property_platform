class VendorVerificationDecision
  class Error < StandardError; end

  def self.call(application_id:, reviewer:, decision:, notes: nil)
    decision = decision.to_s
    unless VendorVerificationReview::DECISIONS.include?(decision)
      raise Error, "Choose an approval or rejection decision."
    end

    normalized_notes = notes.to_s.strip.presence
    if decision == "rejected" &&
        normalized_notes.to_s.length < VendorVerificationReview::MIN_REJECTION_NOTES_LENGTH
      raise Error, "A rejection explanation of at least 10 characters is required."
    end
    if normalized_notes.to_s.length > VendorVerificationReview::MAX_NOTES_LENGTH
      raise Error, "Review notes cannot exceed 2000 characters."
    end

    application = VendorVerificationApplication.find(application_id)
    business = application.vendor_business

    business.with_lock do
      application = business.vendor_verification_applications.lock.find(application_id)
      unless application.status == "submitted" && business.status == "pending"
        raise Error, "Only submitted applications for pending businesses can be reviewed."
      end

      documents = application.vendor_verification_documents
      unless documents.exists? && documents.all? { |document| document.scan_status == "clean" }
        raise Error, "Only applications with security-scanned documents can be reviewed."
      end

      now = Time.current
      application.create_vendor_verification_review!(
        reviewed_by: reviewer,
        decision: decision,
        notes: normalized_notes,
        reviewed_at: now
      )
      application.update!(status: decision, decided_at: now)
      business.update!(
        status: decision == "approved" ? "verified" : "rejected",
        verified_at: decision == "approved" ? now : nil
      )
    end

    application.reload
  end
end
