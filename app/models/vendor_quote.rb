class VendorQuote < ApplicationRecord
  belongs_to :vendor_enquiry
  belongs_to :vendor_membership
  belongs_to :currency

  STATUSES = %w[draft sent accepted rejected expired withdrawn].freeze
  DECISIONS = %w[accepted rejected].freeze

  validates :amount_minor_units, numericality: { only_integer: true, greater_than: 0 }
  validates :description, presence: true, length: { maximum: 10_000 }
  validates :terms, length: { maximum: 10_000 }, allow_nil: true
  validates :response_note, length: { maximum: 2_000 }, allow_nil: true
  validates :status, inclusion: { in: STATUSES }
  validate :membership_must_belong_to_enquiry_vendor
  validate :currency_must_be_supported_by_vendor_country
  validate :enquiry_must_be_open_for_quotation

  scope :recent, -> { order(created_at: :desc, id: :desc) }
  scope :active, -> { where(status: %w[draft sent]) }

  def send_to_customer!
    vendor_enquiry.vendor_business.with_lock do
      raise ActiveRecord::RecordInvalid, self if vendor_enquiry.vendor_business.status == "closed"
      raise ActiveRecord::RecordInvalid, self unless draft?
      raise ActiveRecord::RecordInvalid, self if expires_at.blank? || expires_at <= Time.current

      update!(status: "sent", sent_at: Time.current)
      VendorQuoteDeliveryJob.perform_later(id)
      VendorQuoteExpiryJob.set(wait_until: expires_at).perform_later(id)
      vendor_enquiry.update!(status: "quoted") unless vendor_enquiry.status == "quoted"
    end
  end

  def withdraw!
    raise ActiveRecord::RecordInvalid, self unless status == "sent"

    transaction do
      update!(status: "withdrawn")
      if vendor_enquiry.vendor_quotes.where(status: "sent").where.not(id: id).none?
        vendor_enquiry.update!(status: "in_progress")
      end
      true
    end
  end

  def decide!(decision:, note: nil)
    raise ArgumentError, "Invalid quote decision" unless DECISIONS.include?(decision)
    raise ActiveRecord::RecordInvalid, self unless status == "sent"
    raise ActiveRecord::RecordInvalid, self if expires_at.blank? || expires_at <= Time.current

    vendor_enquiry.vendor_business.with_lock do
      raise ActiveRecord::RecordInvalid, self if vendor_enquiry.vendor_business.status == "closed"

      transaction do
        update!(status: decision, responded_at: Time.current, response_note: note)
        if decision == "accepted"
          vendor_enquiry.update!(status: "won")
          VendorWorkOrder.create!(
            vendor_quote: self,
            vendor_enquiry: vendor_enquiry,
            vendor_business: vendor_enquiry.vendor_business,
            vendor_membership: vendor_membership
          )
        else
          vendor_enquiry.update!(status: "in_progress")
        end
      end
    end
  end

  def response_token
    Rails.application.message_verifier(:vendor_quote_response).generate(
      { quote_id: id },
      purpose: :vendor_quote_response,
      expires_at: expires_at
    )
  end

  def expire!
    return false unless status == "sent" && expires_at.present? && expires_at <= Time.current

    update!(status: "expired")
  end

  def draft?
    status == "draft"
  end

  private

  def membership_must_belong_to_enquiry_vendor
    return if vendor_membership.blank? || vendor_enquiry.blank?
    return if vendor_membership.vendor_business_id == vendor_enquiry.vendor_business_id

    errors.add(:vendor_membership, "must belong to the enquiry vendor")
  end

  def enquiry_must_be_open_for_quotation
    return if vendor_enquiry.blank? || %w[new in_progress quoted].include?(vendor_enquiry.status)

    errors.add(:vendor_enquiry, "is no longer accepting quotations")
  end

  def currency_must_be_supported_by_vendor_country
    return if currency.blank? || vendor_enquiry.blank?
    return if vendor_enquiry.vendor_business.country.supports_currency?(currency)

    errors.add(:currency, "is not supported by the vendor's country")
  end
end
