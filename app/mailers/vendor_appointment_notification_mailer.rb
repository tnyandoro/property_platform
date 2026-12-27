class VendorAppointmentNotificationMailer < ApplicationMailer
  def notification
    @notification = params.fetch(:notification)
    @appointment = @notification.vendor_appointment
    @vendor = @appointment.vendor_business
    frontend_url = ENV.fetch("FRONTEND_URL", "http://localhost:5173").delete_suffix("/")

    headers["X-Resend-Idempotency-Key"] = "vendor-appointment-notification/#{@notification.id}"

    event_message = case @notification.event_type
    when "requested" then "A customer has requested an appointment with #{@vendor.business_name}."
    when "confirmed" then "#{@vendor.business_name} confirmed your appointment."
    when "declined" then "#{@vendor.business_name} declined your appointment request."
    when "cancelled" then "Your appointment with #{@vendor.business_name} was cancelled."
    when "customer_cancelled" then "A customer cancelled their appointment with #{@vendor.business_name}."
    when "reschedule_requested" then "A customer has requested a change to their appointment with #{@vendor.business_name}."
    when "reschedule_accepted" then "#{@vendor.business_name} accepted your appointment rescheduling request."
    when "reschedule_declined" then "#{@vendor.business_name} declined your appointment rescheduling request. Your original booking remains in place."
    when "reminder_24_hours" then "Reminder: your appointment with #{@vendor.business_name} is scheduled for tomorrow."
    when "reminder_1_hour" then "Reminder: your appointment with #{@vendor.business_name} starts in about one hour."
    when "customer_feedback_received" then "A customer left feedback about their appointment with #{@vendor.business_name}."
    when "vendor_feedback_responded" then "#{@vendor.business_name} responded to your appointment feedback."
    end

    details = [
      "Appointment: #{@appointment.subject}",
      "Date and time: #{@appointment.starts_at.in_time_zone(@vendor.time_zone).strftime('%A, %d %B %Y at %H:%M %Z')}",
      "Duration: #{@appointment.duration_minutes} minutes"
    ]
    if @notification.event_type == "reschedule_requested"
      details += [
        "Proposed date and time: #{@appointment.reschedule_requested_starts_at.in_time_zone(@vendor.time_zone).strftime('%A, %d %B %Y at %H:%M %Z')}",
        "Proposed duration: #{@appointment.reschedule_requested_duration_minutes} minutes"
      ]
    end
    if @notification.recipient_type == "vendor"
      details += ["Customer: #{@appointment.customer_name}", "Email: #{@appointment.customer_email}", "Phone: #{@appointment.customer_phone}"]
    end
    details << "Cancellation notice: The customer cancelled this appointment." if @notification.event_type == "customer_cancelled"
    details << "Cancellation reason: #{@appointment.cancellation_reason}" if @appointment.cancellation_reason.present?
    details << "Vendor response: #{@appointment.vendor_response}" if @appointment.vendor_response.present?
    details << "Customer rating: #{@appointment.customer_rating}/5" if @appointment.customer_rating.present?
    details << "Customer feedback: #{@appointment.customer_feedback}" if @notification.event_type == "customer_feedback_received"
    details << "Vendor feedback response: #{@appointment.vendor_feedback_response}" if @notification.event_type == "vendor_feedback_responded"

    body = [
      "Hello #{@notification.recipient_name},", "",
      event_message, "", *details, "",
      "Sign in to PropaKeep to manage your appointments:",
      frontend_url, "", "This is an automated notification from PropaKeep."
    ].join("\n")

    mail(to: @notification.recipient_email, subject: "PropaKeep appointment: #{@notification.event_type}", body: body)
  end
end
