class VendorVerificationSubmission
  class Error < StandardError; end

  REQUIRED_PROFILE_FIELDS = %i[description].freeze

  def self.call(vendor_business:, actor:)
    application = nil

    vendor_business.with_lock do
      unless %w[pending rejected].include?(vendor_business.status)
        raise Error, "This business cannot submit verification in its current status."
      end

      application = vendor_business.vendor_verification_applications.lock.find_by(status: "draft")
      raise Error, "There is no draft verification application to submit." unless application

      validate_profile!(vendor_business)
      validate_documents!(application)

      now = Time.current
      application.update!(
        status: "submitted",
        submitted_by: actor,
        submitted_at: now,
        profile_snapshot: profile_snapshot(vendor_business)
      )
      vendor_business.update!(status: "pending", verified_at: nil) if vendor_business.status == "rejected"
    end

    application.reload
  end

  def self.validate_profile!(business)
    REQUIRED_PROFILE_FIELDS.each do |field|
      raise Error, "Complete your business description before submitting." if business.public_send(field).blank?
    end

    unless business.service_categories.active.exists?
      raise Error, "Choose at least one active service category before submitting."
    end

    unless business.vendor_service_areas.exists?
      raise Error, "Add at least one service area before submitting."
    end
  end
  private_class_method :validate_profile!

  def self.validate_documents!(application)
    documents = application.vendor_verification_documents
    raise Error, "Upload at least one verification document before submitting." if documents.none?
    raise Error, "All verification documents must pass security scanning before submission." unless documents.all? { |document| document.scan_status == "clean" }
  end
  private_class_method :validate_documents!

  def self.profile_snapshot(business)
    {
      "business_name" => business.business_name,
      "legal_name" => business.legal_name,
      "business_type" => business.business_type,
      "registration_number" => business.registration_number,
      "registration_country_iso_code" => business.registration_country&.iso_code,
      "country_iso_code" => business.country.iso_code,
      "contact_email" => business.contact_email,
      "contact_phone" => business.contact_phone,
      "website_url" => business.website_url,
      "description" => business.description,
      "service_categories" => business.service_categories.active.ordered.pluck(:id, :name).map do |id, name|
        { "id" => id, "name" => name }
      end,
      "service_areas" => business.vendor_service_areas.includes(:country).order(:created_at).map do |area|
        {
          "country_iso_code" => area.country.iso_code,
          "region" => area.region,
          "city" => area.city,
          "suburb" => area.suburb,
          "postal_code" => area.postal_code,
          "coverage_radius_km" => area.coverage_radius_km
        }
      end
    }
  end
  private_class_method :profile_snapshot
end
