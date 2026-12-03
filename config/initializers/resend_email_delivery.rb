require Rails.root.join("lib/resend_email_delivery")

ActionMailer::Base.add_delivery_method :resend, ResendEmailDelivery
