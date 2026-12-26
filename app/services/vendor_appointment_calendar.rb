class VendorAppointmentCalendar
  def initialize(appointments, calendar_name:, include_customer_details: false)
    @appointments = appointments
    @calendar_name = calendar_name
    @include_customer_details = include_customer_details
  end

  def render
    lines = [
      "BEGIN:VCALENDAR",
      "VERSION:2.0",
      "PRODID:-//PropaKeep//Vendor Appointments//EN",
      "CALSCALE:GREGORIAN",
      "METHOD:PUBLISH",
      property("X-WR-CALNAME", @calendar_name)
    ]
    @appointments.each { |appointment| lines.concat(event_lines(appointment)) }
    lines << "END:VCALENDAR"
    lines.map { |line| fold(line) }.join("\r\n") + "\r\n"
  end

  private

  def event_lines(appointment)
    vendor = appointment.vendor_business
    description = [vendor.business_name, appointment.message].compact_blank
    if @include_customer_details
      description << "Customer: #{appointment.customer_name}"
      description << "Phone: #{appointment.customer_phone}"
    end
    [
      "BEGIN:VEVENT",
      "UID:vendor-appointment-#{appointment.id}@propakeep",
      "DTSTAMP:#{timestamp(Time.current)}",
      "DTSTART:#{timestamp(appointment.starts_at)}",
      "DTEND:#{timestamp(appointment.starts_at + appointment.duration_minutes.minutes)}",
      property("SUMMARY", appointment.subject),
      property("DESCRIPTION", description.join("\n")),
      property("LOCATION", vendor.business_name),
      "STATUS:#{appointment.status == "confirmed" ? "CONFIRMED" : "TENTATIVE"}",
      "SEQUENCE:#{appointment.updated_at.to_i}",
      "END:VEVENT"
    ]
  end

  def timestamp(value)
    value.utc.strftime("%Y%m%dT%H%M%SZ")
  end

  def property(name, value)
    "#{name}:#{escape(value)}"
  end

  def escape(value)
    value.to_s.gsub("\\", "\\\\").gsub("\r\n", "\n").gsub("\r", "\n")
      .gsub("\n", "\\n").gsub(",", "\\,").gsub(";", "\\;")
  end

  def fold(line)
    chunks = []
    current = +""
    line.each_char do |character|
      if current.bytesize + character.bytesize > 73
        chunks << current
        current = +" #{character}"
      else
        current << character
      end
    end
    chunks << current
    chunks.join("\r\n")
  end
end
