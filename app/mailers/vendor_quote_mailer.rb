class VendorQuoteMailer < ApplicationMailer
  def quote
    @quote = params.fetch(:quote)
    @enquiry = @quote.vendor_enquiry
    @vendor = @enquiry.vendor_business
    @currency = @quote.currency
    frontend_url = ENV.fetch("FRONTEND_URL", "http://localhost:5173").delete_suffix("/")
    @response_url = "#{frontend_url}/marketplace/quotes/#{@quote.id}/respond?token=#{ERB::Util.url_encode(@quote.response_token)}"

    headers["X-Resend-Idempotency-Key"] = "vendor-quote/#{@quote.id}"

    body = [
      "Hello #{@enquiry.contact_name},",
      "",
      "#{@vendor.business_name} has sent you a quotation for: #{@enquiry.subject}",
      "",
      "Quote amount: #{@currency.symbol} #{format_amount(@quote.amount_minor_units, @currency.decimal_places)} #{@currency.code}",
      "",
      @quote.description,
      "",
      ("Terms: #{@quote.terms}" if @quote.terms.present?),
      "Valid until: #{@quote.expires_at.in_time_zone.strftime('%d %B %Y at %H:%M %Z')}",
      "",
      "Review and respond to this quotation using this secure link before it expires:",
      @response_url,
      "",
      "This is an automated message from PropaKeep."
    ].compact.join("\n")

    mail(to: @enquiry.contact_email, subject: "Quotation from #{@vendor.business_name}: #{@enquiry.subject}", body: body)
  end

  private

  def format_amount(minor_units, decimal_places)
    format("%.#{decimal_places}f", minor_units.to_d / (10**decimal_places))
  end
end
