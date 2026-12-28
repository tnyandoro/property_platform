class VendorQuoteExpiryJob < ApplicationJob
  queue_as :default

  def perform(quote_id)
    VendorQuote.find_by(id: quote_id)&.expire!
  end
end
