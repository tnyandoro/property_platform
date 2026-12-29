require "digest"

class VendorRegistration
  MIN_PASSWORD_LENGTH = 8
  MAX_PASSWORD_BYTES = 72
  MAX_NAME_LENGTH = 100

  Result = Struct.new(:user, :vendor_business, :membership, keyword_init: true)

  def self.call(**attributes)
    new(**attributes).call
  end

  def initialize(first_name:, last_name:, email:, password:, password_confirmation:,
                 business_name:, business_type:, country_iso_code:, contact_email:,
                 contact_phone:, legal_name: nil, registration_number: nil,
                 registration_country_iso_code: nil, website_url: nil, description: nil,
                 email_verification_token_digest: nil, email_verification_sent_at: nil)
    @first_name = first_name.to_s.strip
    @last_name = last_name.to_s.strip
    @email = email.to_s.strip.downcase
    @password = password.to_s
    @password_confirmation = password_confirmation.to_s
    @business_name = business_name.to_s.strip
    @business_type = business_type.to_s
    @country_iso_code = country_iso_code.to_s.strip.upcase
    @contact_email = contact_email.to_s.strip.downcase
    @contact_phone = contact_phone.to_s.strip
    @legal_name = legal_name.to_s.strip.presence
    @registration_number = registration_number.to_s.strip.presence
    @registration_country_iso_code = registration_country_iso_code.to_s.strip.upcase.presence
    @website_url = website_url.to_s.strip.presence
    @description = description.to_s.strip.presence
    @email_verification_token_digest = email_verification_token_digest
    @email_verification_sent_at = email_verification_sent_at
  end

  def call
    validate_input!
    result = nil

    ActiveRecord::Base.transaction do
      acquire_email_lock!
      ensure_email_available!

      country = Country.active.find_by(iso_code: @country_iso_code)
      raise ArgumentError, "Choose a supported country" unless country

      registration_country = if @registration_country_iso_code.present?
        Country.active.find_by(iso_code: @registration_country_iso_code)
      end
      if @registration_country_iso_code.present? && registration_country.nil?
        raise ArgumentError, "Choose a supported registration country"
      end

      user = User.create!(
        email: @email,
        first_name: @first_name,
        last_name: @last_name,
        password: @password,
        password_confirmation: @password_confirmation,
        organization_role: "member",
        skip_initial_organization_membership: true,
        email_verification_token_digest: @email_verification_token_digest,
        email_verification_sent_at: @email_verification_sent_at
      )

      vendor_business = VendorBusiness.create!(
        business_name: @business_name,
        legal_name: @legal_name,
        slug: unique_slug,
        business_type: @business_type,
        registration_number: @registration_number,
        registration_country: registration_country,
        country: country,
        contact_email: @contact_email,
        contact_phone: @contact_phone,
        website_url: @website_url,
        description: @description,
        status: "pending"
      )

      VendorVerificationApplication.create!(
        vendor_business: vendor_business,
        status: "draft"
      )

      membership = VendorMemberships::Manage.create!(
        vendor_business: vendor_business,
        actor: nil,
        attributes: { user: user, role: "owner", status: "active" }
      )
      result = Result.new(user: user, vendor_business: vendor_business, membership: membership)
    end

    result
  end

  private

  def validate_input!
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
    raise ArgumentError, "Business name is required" if @business_name.blank?
    raise ArgumentError, "Business name is too long" if @business_name.length > 150
    raise ArgumentError, "Choose a valid business type" unless VendorBusiness::BUSINESS_TYPES.include?(@business_type)
    raise ArgumentError, "Contact email is invalid" unless URI::MailTo::EMAIL_REGEXP.match?(@contact_email)
    raise ArgumentError, "Contact phone is required" if @contact_phone.blank?
    raise ArgumentError, "Registration number and registration country must be provided together" if @registration_number.present? != @registration_country_iso_code.present?
  end

  def acquire_email_lock!
    lock_key = Digest::SHA256.hexdigest(@email)[0, 15].to_i(16)
    ActiveRecord::Base.connection.select_value(
      "SELECT 1 FROM (SELECT pg_advisory_xact_lock(#{lock_key})) AS vendor_registration_lock"
    )
  end

  def ensure_email_available!
    return unless User.where("LOWER(email) = ?", @email).exists?

    raise ArgumentError, "An account with this email already exists. Please sign in or reset your password."
  end

  def unique_slug
    base = @business_name.parameterize.presence || "vendor"
    slug = base.first(135)
    return slug unless VendorBusiness.exists?(slug: slug)

    candidate = "#{slug}-#{SecureRandom.hex(4)}"
    candidate.first(150)
  end
end
