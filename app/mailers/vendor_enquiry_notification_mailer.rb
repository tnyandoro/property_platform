class VendorEnquiryNotificationMailer < ApplicationMailer
  def notification
    @notification = params.fetch(:notification)
    @enquiry = @notification.vendor_enquiry
    @vendor = @enquiry.vendor_business
    @recipient = @notification.vendor_membership.user
    frontend_url = ENV.fetch("FRONTEND_URL", "http://localhost:5173").delete_suffix("/")

    headers["X-Resend-Idempotency-Key"] = "vendor-enquiry-notification/#{@notification.id}"

    body = [
      "Hello #{@recipient.first_name},",
      "",
      "A new enquiry has been submitted to #{@vendor.business_name}.",
      "",
      "Subject: #{@enquiry.subject}",
      "From: #{@enquiry.contact_name}",
      "Email: #{@enquiry.contact_email}",
      "Phone: #{@enquiry.contact_phone}",
      "",
      @enquiry.message,
      "",
      "Sign in to PropaKeep to review and manage this enquiry:",
      frontend_url,
      "",
      "This is an automated notification from PropaKeep."
    ].join("\n")

    mail(
      to: @recipient.email,
      subject: "New vendor enquiry: #{@enquiry.subject}",
      body: body
    )
  end
end
