require Rails.root.join("app/mailers/resend_delivery_method")

ActionMailer::Base.add_delivery_method(
  :resend,
  ResendDeliveryMethod,
  api_key: -> { ENV["RESEND_API_KEY"] }
)
