class ApplicationMailer < ActionMailer::Base
  default from: -> { ENV.fetch("MAILER_FROM", "PropaKeep <estate360@saraphim.co.za>") }
  layout false
end
