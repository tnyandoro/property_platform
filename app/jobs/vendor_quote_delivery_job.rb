class VendorQuoteDeliveryJob < ApplicationJob
  queue_as :mailers

  retry_on StandardError, wait: 1.minute, attempts: 3

  def perform(quote_id)
    quote = VendorQuote.includes(:currency, vendor_enquiry: :vendor_business).find(quote_id)
    return unless quote.status == "sent"

    VendorQuoteMailer.with(quote: quote).quote.deliver_now
  end
end
