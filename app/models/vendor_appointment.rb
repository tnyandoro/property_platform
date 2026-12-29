class VendorAppointment < ApplicationRecord
  include VendorBusinessActivityGuard
  belongs_to :vendor_business
  belongs_to :user, optional: true
  has_many :vendor_appointment_notifications, dependent: :restrict_with_error

  STATUSES = %w[requested confirmed declined cancelled completed].freeze
  DURATIONS = [ 15, 30, 45, 60, 90, 120, 180, 240, 480 ].freeze

  validates :customer_name, :customer_email, :customer_phone, :subject, :starts_at, presence: true
  validates :customer_name, length: { maximum: 120 }
  validates :customer_email, length: { maximum: 254 }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :customer_phone, length: { maximum: 40 }
  validates :subject, length: { maximum: 180 }
  validates :message, length: { maximum: 3000 }
  validates :cancellation_reason, length: { maximum: 500 }, allow_blank: true
  validates :cancellation_initiator, inclusion: { in: %w[customer vendor] }, allow_nil: true
  validates :status, inclusion: { in: STATUSES }
  validates :duration_minutes, inclusion: { in: DURATIONS }
  validate :appointment_must_fit_availability, on: %i[create reschedule]
  validate :appointment_must_be_in_the_future, on: %i[create reschedule]
  validate :appointment_must_not_overlap, on: %i[create reschedule]
  validates :customer_rating, inclusion: { in: 1..5 }, allow_nil: true
  validates :customer_feedback, length: { maximum: 2000 }, allow_blank: true
  validates :vendor_feedback_response, length: { maximum: 2000 }, allow_blank: true
  validates :vendor_feedback_response, presence: true, if: -> { vendor_feedback_responded_at.present? }
  validate :vendor_feedback_response_metadata_must_be_consistent
  validate :customer_feedback_fields_must_be_consistent
  validate :response_metadata_must_be_consistent
  validate :reschedule_request_metadata_must_be_consistent

  scope :upcoming, -> { where("starts_at >= ?", Time.current).where(status: %w[requested confirmed]).order(:starts_at) }

  after_create_commit :notify_vendor_members
  after_update_commit :notify_customer_of_status_change, if: :saved_change_to_status?
  after_update_commit :notify_vendor_of_customer_cancellation, if: :saved_change_to_status?
  after_update_commit :notify_vendor_of_customer_feedback, if: :saved_change_to_customer_rating?
  after_update_commit :notify_customer_of_vendor_feedback_response, if: :saved_change_to_vendor_feedback_response?

  def respond!(decision:, response: nil)
    raise ActiveRecord::RecordInvalid, self unless status == "requested"
    raise ArgumentError, "Invalid appointment decision" unless %w[confirmed declined].include?(decision)

    with_lock do
      raise ActiveRecord::RecordInvalid, self unless status == "requested"
      update!(status: decision, vendor_response: response, responded_at: Time.current)
    end
  end

  def submit_customer_feedback!(rating:, feedback:)
    with_lock do
      raise ActiveRecord::RecordInvalid, self unless status == "completed"
      raise ActiveRecord::RecordInvalid, self if customer_rating.present? || customer_feedback.present?

      update!(customer_rating: rating, customer_feedback: feedback)
    end
  end

  def respond_to_customer_feedback!(response:)
    with_lock do
      raise ActiveRecord::RecordInvalid, self unless status == "completed" && customer_rating.present?
      raise ActiveRecord::RecordInvalid, self if vendor_feedback_response.present?
      raise ActiveRecord::RecordInvalid, self if response.to_s.strip.blank?

      update!(vendor_feedback_response: response.to_s.strip, vendor_feedback_responded_at: Time.current)
    end
  end

  def complete!
    with_lock do
      raise ActiveRecord::RecordInvalid, self unless status == "confirmed"
      raise ActiveRecord::RecordInvalid, self unless starts_at + duration_minutes.minutes <= Time.current

      update!(status: "completed", responded_at: Time.current)
    end
  end

  def cancel!(reason: nil, cancelled_by: "customer")
    raise ArgumentError, "Invalid cancellation initiator" unless %w[customer vendor].include?(cancelled_by)
    raise ActiveRecord::RecordInvalid, self unless %w[requested confirmed].include?(status)

    update!(
      status: "cancelled",
      cancellation_reason: reason.to_s.strip.presence,
      cancellation_initiator: cancelled_by,
      responded_at: responded_at || Time.current,
      reschedule_requested_starts_at: nil,
      reschedule_requested_duration_minutes: nil,
      reschedule_requested_at: nil
    )
  end

  def request_reschedule!(starts_at:, duration_minutes:)
    with_lock do
      raise ActiveRecord::RecordInvalid, self unless status == "confirmed" && self.starts_at > Time.current
      raise ActiveRecord::RecordInvalid, self if reschedule_requested_at.present?

      original_start = self.starts_at
      original_duration = self.duration_minutes
      self.starts_at = starts_at
      self.duration_minutes = duration_minutes
      valid_request = valid?(:reschedule)
      validation_messages = errors.full_messages
      self.starts_at = original_start
      self.duration_minutes = original_duration

      unless valid_request
        errors.clear
        validation_messages.each { |message| errors.add(:base, message) }
        raise ActiveRecord::RecordInvalid, self
      end

      update!(
        reschedule_requested_starts_at: starts_at,
        reschedule_requested_duration_minutes: duration_minutes,
        reschedule_requested_at: Time.current
      )
      notify_vendor_reschedule_request
    end
  end

  def respond_to_reschedule!(decision:)
    raise ArgumentError, "Decision must be accepted or declined" unless %w[accepted declined].include?(decision)

    with_lock do
      raise ActiveRecord::RecordInvalid, self unless status == "confirmed" && reschedule_requested_at.present?

      if decision == "accepted"
        self.starts_at = reschedule_requested_starts_at
        self.duration_minutes = reschedule_requested_duration_minutes
        self.reschedule_requested_starts_at = nil
        self.reschedule_requested_duration_minutes = nil
        self.reschedule_requested_at = nil
        unless valid?(:reschedule)
          raise ActiveRecord::RecordInvalid, self
        end
        save!
      else
        update!(
          reschedule_requested_starts_at: nil,
          reschedule_requested_duration_minutes: nil,
          reschedule_requested_at: nil
        )
      end
      notify_customer_of_reschedule_response(decision)
    end
  end

  private

  def notify_vendor_members
    vendor_business.vendor_memberships.active.where(role: %w[ owner manager ]).includes(:user).find_each do |membership|
      recipient = membership.user
      next if recipient.blank? || recipient.email.blank?

      vendor_appointment_notifications.create!(
        event_type: "requested",
        recipient_type: "vendor",
        recipient_email: recipient.email,
        recipient_name: [ recipient.first_name, recipient.last_name ].compact.join(" ").presence || recipient.email
      )
    end
  rescue StandardError => error
    Rails.logger.error("Vendor appointment notifications could not be created for #{id}: #{error.class}: #{error.message}")
  end

  def notify_vendor_reschedule_request
    vendor_business.vendor_memberships.active.where(role: %w[ owner manager ]).includes(:user).find_each do |membership|
      recipient = membership.user
      next if recipient.blank? || recipient.email.blank?

      vendor_appointment_notifications.create!(
        event_type: "reschedule_requested",
        recipient_type: "vendor",
        recipient_email: recipient.email,
        recipient_name: [ recipient.first_name, recipient.last_name ].compact.join(" ").presence || recipient.email
      )
    end
  rescue StandardError => error
    Rails.logger.error("Vendor reschedule notifications could not be created for #{id}: #{error.class}: #{error.message}")
  end

  def notify_customer_of_reschedule_response(decision)
    return if customer_email.blank?

    vendor_appointment_notifications.create!(
      event_type: "reschedule_#{decision}",
      recipient_type: "customer",
      recipient_email: customer_email,
      recipient_name: customer_name
    )
  rescue StandardError => error
    Rails.logger.error("Customer reschedule notification could not be created for #{id}: #{error.class}: #{error.message}")
  end

  def notify_customer_of_status_change
    event = saved_change_to_status&.last
    return unless %w[confirmed declined cancelled].include?(event)
    return if customer_email.blank?

    vendor_appointment_notifications.create!(
      event_type: event,
      recipient_type: "customer",
      recipient_email: customer_email,
      recipient_name: customer_name
    )
  rescue StandardError => error
    Rails.logger.error("Customer appointment notification could not be created for #{id}: #{error.class}: #{error.message}")
  end

  def notify_vendor_of_customer_cancellation
    return unless saved_change_to_status&.last == "cancelled" && cancellation_initiator == "customer"

    vendor_business.vendor_memberships.active.where(role: %w[owner manager]).includes(:user).find_each do |membership|
      recipient = membership.user
      next if recipient.blank? || recipient.email.blank?

      vendor_appointment_notifications.create!(
        event_type: "customer_cancelled",
        recipient_type: "vendor",
        recipient_email: recipient.email,
        recipient_name: [ recipient.first_name, recipient.last_name ].compact.join(" ").presence || recipient.email
      )
    end
  rescue StandardError => error
    Rails.logger.error("Vendor customer-cancellation notification could not be created for #{id}: #{error.class}: #{error.message}")
  end

  def notify_vendor_of_customer_feedback
    vendor_business.vendor_memberships.active.where(role: %w[owner manager]).includes(:user).find_each do |membership|
      recipient = membership.user
      next if recipient.blank? || recipient.email.blank?

      vendor_appointment_notifications.create!(
        event_type: "customer_feedback_received",
        recipient_type: "vendor",
        recipient_email: recipient.email,
        recipient_name: [ recipient.first_name, recipient.last_name ].compact.join(" ").presence || recipient.email
      )
    end
  rescue StandardError => error
    Rails.logger.error("Vendor customer-feedback notification could not be created for #{id}: #{error.class}: #{error.message}")
  end

  def notify_customer_of_vendor_feedback_response
    return if customer_email.blank?

    vendor_appointment_notifications.create!(
      event_type: "vendor_feedback_responded",
      recipient_type: "customer",
      recipient_email: customer_email,
      recipient_name: customer_name
    )
  rescue StandardError => error
    Rails.logger.error("Customer vendor-feedback notification could not be created for #{id}: #{error.class}: #{error.message}")
  end

  def appointment_must_fit_availability
    return if vendor_business.blank? || starts_at.blank? || duration_minutes.blank?

    zone = ActiveSupport::TimeZone[vendor_business.time_zone]
    unless zone
      errors.add(:vendor_business, "has an invalid time zone")
      return
    end

    local_start = starts_at.in_time_zone(zone)
    local_end = (starts_at + duration_minutes.minutes).in_time_zone(zone)
    date = local_start.to_date
    exception = vendor_business.vendor_availability_exceptions.find_by(exception_on: date)

    if exception
      unless exception.available? && inside_window?(local_start, local_end, exception.starts_at, exception.ends_at)
        errors.add(:starts_at, "is outside the vendor's availability")
      end
      return
    end

    windows = vendor_business.vendor_availability_rules.for_weekday(local_start.wday)
    fits = windows.any? { |window| inside_window?(local_start, local_end, window.starts_at, window.ends_at) }
    errors.add(:starts_at, "is outside the vendor's availability") unless fits
  end

  def inside_window?(local_start, local_end, window_start, window_end)
    return false if window_start.blank? || window_end.blank?

    start_minutes = local_start.hour * 60 + local_start.min
    end_minutes = local_end.hour * 60 + local_end.min
    window_start_minutes = window_start.hour * 60 + window_start.min
    window_end_minutes = window_end.hour * 60 + window_end.min
    start_minutes >= window_start_minutes && end_minutes <= window_end_minutes && local_start.to_date == local_end.to_date
  end

  def appointment_must_be_in_the_future
    return if starts_at.blank? || starts_at > Time.current

    errors.add(:starts_at, "must be in the future")
  end

  def appointment_must_not_overlap
    return if vendor_business.blank? || starts_at.blank? || duration_minutes.blank?

    vendor_business.with_lock do
      finish = starts_at + duration_minutes.minutes
      appointments = vendor_business.vendor_appointments.where(status: %w[requested confirmed])
      appointments = appointments.where.not(id: id) if persisted?
      overlap = appointments
        .where("starts_at < ? AND starts_at + (duration_minutes * interval '1 minute') > ?", finish, starts_at)
        .exists?
      errors.add(:starts_at, "conflicts with another appointment") if overlap
    end
  end

  def customer_feedback_fields_must_be_consistent
    if customer_rating.present? != customer_feedback.present?
      errors.add(:base, "A rating and written feedback must be provided together")
    end
  end

  def vendor_feedback_response_metadata_must_be_consistent
    if vendor_feedback_response.present? != vendor_feedback_responded_at.present?
      errors.add(:base, "Vendor feedback response and response timestamp must be provided together")
    end
  end

  def response_metadata_must_be_consistent
    if %w[declined completed].include?(status) && responded_at.blank?
      errors.add(:responded_at, "must be present for this status")
    end
    errors.add(:vendor_response, "is too long") if vendor_response.present? && vendor_response.length > 2000
  end

  def reschedule_request_metadata_must_be_consistent
    values = [ reschedule_requested_starts_at, reschedule_requested_duration_minutes, reschedule_requested_at ]
    errors.add(:base, "Reschedule request details must be provided together") if values.any?(&:present?) && values.any?(&:blank?)
    if reschedule_requested_duration_minutes.present? && !DURATIONS.include?(reschedule_requested_duration_minutes)
      errors.add(:reschedule_requested_duration_minutes, "is invalid")
    end
  end
end
