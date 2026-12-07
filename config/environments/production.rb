require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.active_job.queue_adapter = :solid_queue

  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Store uploaded files on Cloudinary.
  config.active_storage.service = :cloudinary

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  # config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  # config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  # config.cache_store = :mem_cache_store

  # Ignore bad email addresses and raise delivery errors when Resend is configured.
  # config.action_mailer.raise_delivery_errors = false

  # Set host to be used by links generated in mailer templates.
  frontend_uri = URI.parse(ENV.fetch("FRONTEND_URL"))
  raise "FRONTEND_URL must use HTTPS and include a host" unless
    frontend_uri.is_a?(URI::HTTPS) && frontend_uri.host.present?

  config.action_mailer.default_url_options = {
    host: frontend_uri.host,
    protocol: frontend_uri.scheme
  }

  # Use Resend's HTTPS API because SMTP connections may be blocked by the hosting provider.
  if ENV["RESEND_API_KEY"].present?
    config.action_mailer.delivery_method = :resend
    config.action_mailer.perform_deliveries = true
    config.action_mailer.raise_delivery_errors = true
  else
    config.action_mailer.perform_deliveries = false
  end

  # Enable locale fallbacks for I18n.
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other Host header attacks.
  # config.hosts = [ "api.example.com" ]
end
