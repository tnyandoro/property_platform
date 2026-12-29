class ScanVendorVerificationDocumentJob < ApplicationJob
  queue_as :default

  retry_on VendorVerificationDocumentScanner::Unavailable,
    wait: 5.minutes,
    attempts: 12

  discard_on ActiveRecord::RecordNotFound

  def perform(document_id)
    VendorVerificationDocumentScanner.call(VendorVerificationDocument.find(document_id))
  end
end
