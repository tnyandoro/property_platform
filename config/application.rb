require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/railtie"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module PropertyPlatform
  class Application < Rails::Application
    # Dotenv loads the repository's .env file during boot. That file may contain
    # a hosted DATABASE_URL intended for deployment. Never let it override the
    # explicit local PostgreSQL databases configured for development and test.
    config.before_configuration do
      environment = ENV.fetch("RAILS_ENV", ENV.fetch("RACK_ENV", "development"))
      ENV.delete("DATABASE_URL") unless environment == "production"
    end

    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1
    config.time_zone = ENV.fetch("APP_TIME_ZONE", "UTC")

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain .rb files, or should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true
  end
end
