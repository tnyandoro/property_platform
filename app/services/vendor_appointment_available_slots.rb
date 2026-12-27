class VendorAppointmentAvailableSlots
  SLOT_INTERVAL_MINUTES = 30
  MAX_RANGE_DAYS = 14

  def initialize(vendor:, from_date:, to_date:, duration_minutes:)
    @vendor = vendor
    @from_date = from_date
    @to_date = to_date
    @duration = duration_minutes.minutes
  end

  def call
    zone = ActiveSupport::TimeZone[@vendor.time_zone]
    return [] unless zone

    range_start = zone.local(@from_date.year, @from_date.month, @from_date.day).beginning_of_day
    range_end = zone.local(@to_date.year, @to_date.month, @to_date.day).end_of_day
    booked = @vendor.vendor_appointments
      .where(status: %w[requested confirmed])
      .where(starts_at: (range_start - VendorAppointment::DURATIONS.max.minutes)...range_end)
      .pluck(:starts_at, :duration_minutes)

    (@from_date..@to_date).flat_map do |date|
      windows_for(date).flat_map do |window_start, window_end|
        build_slots(date, window_start, window_end, zone, booked)
      end
    end
  end

  private

  def windows_for(date)
    exception = @vendor.vendor_availability_exceptions.find_by(exception_on: date)
    if exception
      return [] unless exception.available?

      return [[ exception.starts_at, exception.ends_at ]]
    end

    @vendor.vendor_availability_rules.for_weekday(date.wday).pluck(:starts_at, :ends_at)
  end

  def build_slots(date, window_start, window_end, zone, booked)
    return [] if window_start.blank? || window_end.blank?

    start_minutes = window_start.hour * 60 + window_start.min
    end_minutes = window_end.hour * 60 + window_end.min
    now = Time.current
    slots = []

    (start_minutes...end_minutes).step(SLOT_INTERVAL_MINUTES) do |minute|
      local_start = zone.local(date.year, date.month, date.day, minute / 60, minute % 60)
      local_end = local_start + @duration
      next if local_start <= now || local_end.to_date != date || (local_end.hour * 60 + local_end.min) > end_minutes

      finish = local_start + @duration
      overlaps = booked.any? do |booked_start, booked_duration|
        booked_finish = booked_start + booked_duration.minutes
        local_start < booked_finish && finish > booked_start
      end
      slots << local_start.iso8601 unless overlaps
    end

    slots
  end
end
