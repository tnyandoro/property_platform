require "digest"

class OrganizationRegistration
  ALLOWED_PLANS = %w[starter growth professional].freeze
  MIN_PASSWORD_LENGTH = 8
  MAX_PASSWORD_BYTES = 72
  MAX_NAME_LENGTH = 100

  Result = Struct.new(
    :organization,
    :user,
    :membership,
    :subscription,
    keyword_init: true
  )

  def self.call(organization_name:, first_name:, last_name:, email:, password:, password_confirmation:, plan_code:,
                email_verification_token_digest: nil, email_verification_sent_at: nil)
    new(
      organization_name: organization_name,
      first_name: first_name,
      last_name: last_name,
      email: email,
      password: password,
      password_confirmation: password_confirmation,
      plan_code: plan_code,
      email_verification_token_digest: email_verification_token_digest,
      email_verification_sent_at: email_verification_sent_at
    ).call
  end

  def initialize(organization_name:, first_name:, last_name:, email:, password:, password_confirmation:, plan_code:,
                 email_verification_token_digest: nil, email_verification_sent_at: nil)
    @organization_name = organization_name.to_s.strip
    @first_name = first_name.to_s.strip
    @last_name = last_name.to_s.strip
    @email = email.to_s.strip.downcase
    @password = password.to_s
    @password_confirmation = password_confirmation.to_s
    @plan_code = plan_code.to_s
    @email_verification_token_digest = email_verification_token_digest
    @email_verification_sent_at = email_verification_sent_at
  end

  def call
    validate_input!

    result = nil

    ActiveRecord::Base.transaction do
      acquire_email_lock!
      ensure_email_available!

      organization = Organization.create!(name: @organization_name)

      user = User.create!(
        email: @email,
        first_name: @first_name,
        last_name: @last_name,
        password: @password,
        password_confirmation: @password_confirmation,
        organization_role: "administrator",
        skip_initial_organization_membership: true,
        email_verification_token_digest: @email_verification_token_digest,
        email_verification_sent_at: @email_verification_sent_at
      )

      membership = user.organization_memberships.create!(
        organization: organization,
        role: "administrator",
        status: "active"
      )

      subscription = OrganizationSubscription.start_trial!(
        organization: organization,
        plan_code: @plan_code
      )

      result = Result.new(
        organization: organization,
        user: user,
        membership: membership,
        subscription: subscription
      )
    end

    result
  end

  private

  def validate_input!
    raise ArgumentError, "Organisation name is required" if @organization_name.blank?
    raise ArgumentError, "Organisation name is too long" if @organization_name.length > 150

    raise ArgumentError, "First name is required" if @first_name.blank?
    raise ArgumentError, "First name is too long" if @first_name.length > MAX_NAME_LENGTH

    raise ArgumentError, "Last name is required" if @last_name.blank?
    raise ArgumentError, "Last name is too long" if @last_name.length > MAX_NAME_LENGTH

    raise ArgumentError, "Email is required" if @email.blank?
    raise ArgumentError, "Email is too long" if @email.length > 255
    raise ArgumentError, "Enter a valid email address" unless URI::MailTo::EMAIL_REGEXP.match?(@email)

    raise ArgumentError, "Password must be at least #{MIN_PASSWORD_LENGTH} characters" if @password.length < MIN_PASSWORD_LENGTH
    raise ArgumentError, "Password must not exceed #{MAX_PASSWORD_BYTES} bytes" if @password.bytesize > MAX_PASSWORD_BYTES
    raise ArgumentError, "Password confirmation does not match" unless @password == @password_confirmation

    raise ArgumentError, "Choose a valid subscription plan" unless ALLOWED_PLANS.include?(@plan_code)
  end

  def acquire_email_lock!
    # A stable 60-bit key ensures the same normalised email always gets
    # the same PostgreSQL transaction-level advisory lock.
    lock_key = Digest::SHA256.hexdigest(@email)[0, 15].to_i(16)

    ActiveRecord::Base.connection.select_value(
      "SELECT 1 FROM (SELECT pg_advisory_xact_lock(#{lock_key})) AS registration_lock"
    )
  end

  def ensure_email_available!
    return unless User.where("LOWER(email) = ?", @email).exists?

    raise ArgumentError,
          "An account with this email already exists. Please sign in or reset your password."
  end
end
