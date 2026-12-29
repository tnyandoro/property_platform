require "test_helper"

class MarketplaceVendorAppointmentsTest < ActionDispatch::IntegrationTest
  setup do
    currency = Currency.create!(code: unique_code(3), name: "Test Currency", symbol: "T")
    country = Country.create!(
      iso_code: unique_code(2), name: "Test Country", phone_calling_code: "+999",
      default_currency: currency
    )
    @organization = Organization.create!(name: "Appointment tests #{SecureRandom.hex(3)}")
    @customer = create_user("customer")
    @owner = create_user("owner")
    @outsider = create_user("outsider")
    @vendor = VendorBusiness.create!(
      business_name: "Appointment Vendor #{SecureRandom.hex(3)}",
      slug: "appointment-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: country,
      contact_email: "appointment-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456789", status: "verified", verified_at: Time.current
    )
    @vendor.vendor_memberships.create!(user: @owner, role: "owner")
    @date = 2.days.from_now.to_date
    @vendor.vendor_availability_rules.create!(
      weekday: @date.wday, starts_at: "09:00", ends_at: "17:00"
    )
  end

  test "public availability exposes only active weekly rules and dated exceptions" do
    @vendor.vendor_availability_rules.create!(
      weekday: (@date.wday + 1) % 7, starts_at: "10:00", ends_at: "12:00", active: false
    )
    @vendor.vendor_availability_exceptions.create!(
      exception_on: @date, available: false, note: "Closed for the day"
    )

    get "/api/v1/marketplace/vendors/#{@vendor.slug}/availability", as: :json

    assert_response :success, response.body
    data = response.parsed_body.fetch("data")
    assert_equal "Africa/Johannesburg", data.fetch("time_zone")
    assert_equal [ @date.wday ], data.fetch("weekly_rules").map { |rule| rule.fetch("weekday") }
    assert_equal "Closed for the day", data.fetch("exceptions").sole.fetch("note")
  end

  test "public slot search excludes occupied times and returns vendor-local timestamps" do
    assert_recognizes(
      { controller: "api/v1/marketplace/vendor_appointments", action: "available_slots", vendor_slug: @vendor.slug },
      { path: "/api/v1/marketplace/vendors/#{@vendor.slug}/availability/slots", method: :get }
    )
    create_appointment(time: "10:00")

    get "/api/v1/marketplace/vendors/#{@vendor.slug}/availability/slots",
      params: { from: @date.iso8601, to: @date.iso8601, duration_minutes: 60 }

    assert_response :success, response.body
    data = response.parsed_body.fetch("data")
    assert_equal "Africa/Johannesburg", data.fetch("time_zone")
    starts = data.fetch("slots").map { |value| Time.iso8601(value).in_time_zone("Africa/Johannesburg").strftime("%H:%M") }
    assert_includes starts, "09:00"
    assert_not_includes starts, "09:30"
    assert_not_includes starts, "10:00"
    assert_includes starts, "11:00"
  end

  test "public slot search respects closed and special-hours exceptions" do
    @vendor.vendor_availability_exceptions.create!(exception_on: @date, available: false, note: "Closed")
    get "/api/v1/marketplace/vendors/#{@vendor.slug}/availability/slots",
      params: { from: @date.iso8601, to: @date.iso8601, duration_minutes: 60 }
    assert_response :success, response.body
    assert_empty response.parsed_body.dig("data", "slots")

    @vendor.vendor_availability_exceptions.find_by!(exception_on: @date).update!(
      available: true, starts_at: "13:00", ends_at: "15:00"
    )
    get "/api/v1/marketplace/vendors/#{@vendor.slug}/availability/slots",
      params: { from: @date.iso8601, to: @date.iso8601, duration_minutes: 60 }
    assert_response :success
    starts = response.parsed_body.dig("data", "slots").map do |value|
      Time.iso8601(value).in_time_zone("Africa/Johannesburg").strftime("%H:%M")
    end
    assert_equal %w[13:00 13:30 14:00], starts
  end

  test "public slot search rejects unsupported durations and oversized date ranges" do
    get "/api/v1/marketplace/vendors/#{@vendor.slug}/availability/slots",
      params: { from: @date.iso8601, to: 20.days.from_now.to_date.iso8601, duration_minutes: 60 }
    assert_response :bad_request, response.body

    get "/api/v1/marketplace/vendors/#{@vendor.slug}/availability/slots",
      params: { from: @date.iso8601, to: @date.iso8601, duration_minutes: 25 }
    assert_response :bad_request
  end

  test "allows a customer to request an appointment inside vendor availability" do
    post appointment_path, params: { appointment: valid_appointment }, as: :json

    assert_response :created
    data = response.parsed_body.fetch("data")
    assert_equal "requested", data.fetch("status")
    assert_equal @vendor.business_name, data.dig("vendor_business", "name")
    assert_not data.key?("customer")
    assert_equal 1, @vendor.vendor_appointments.count
    notification = VendorAppointmentNotification.sole
    assert_equal "requested", notification.event_type
    assert_equal "vendor", notification.recipient_type
    assert_equal @owner.email, notification.recipient_email
  end

  test "rate limits public appointment requests from the same IP for a vendor" do
    5.times do |index|
      appointment = valid_appointment.merge(
        customer_email: "ip-#{index}@example.com",
        starts_at: appointment_time("#{format("%02d", 9 + index)}:00").iso8601
      )
      post appointment_path, params: { appointment: appointment }, as: :json
      assert_response :created
    end

    post appointment_path,
      params: { appointment: valid_appointment.merge(
        customer_email: "ip-limit@example.com",
        starts_at: appointment_time("15:00").iso8601
      ) },
      as: :json

    assert_response :too_many_requests
    assert_equal "900", response.headers["Retry-After"]
    assert_equal 5, @vendor.vendor_appointments.count
  end

  test "rate limits repeated public appointment requests using the same email" do
    3.times do |index|
      appointment = valid_appointment.merge(
        customer_email: "repeat@example.com",
        starts_at: appointment_time("#{format("%02d", 9 + index)}:00").iso8601
      )
      post appointment_path, params: { appointment: appointment }, as: :json
      assert_response :created
    end

    post appointment_path,
      params: { appointment: valid_appointment.merge(
        customer_email: " REPEAT@example.com ",
        starts_at: appointment_time("12:00").iso8601
      ) },
      as: :json

    assert_response :too_many_requests
    assert_equal 3, @vendor.vendor_appointments.count
  end

  test "rejects appointment requests outside vendor availability" do
    post appointment_path,
      params: { appointment: valid_appointment.merge(starts_at: appointment_time("18:00")) },
      as: :json

    assert_response :unprocessable_entity
    assert_equal 0, @vendor.vendor_appointments.count
  end

  test "rejects overlapping appointments even when both requests are otherwise valid" do
    post appointment_path, params: { appointment: valid_appointment }, as: :json
    assert_response :created

    post appointment_path,
      params: { appointment: valid_appointment.merge(starts_at: appointment_time("09:30")) },
      as: :json

    assert_response :unprocessable_entity
    assert_equal 1, @vendor.vendor_appointments.count
  end

  test "a vendor owner can confirm an appointment and view customer contact details" do
    appointment = create_appointment

    post vendor_appointment_response_path(appointment),
      params: { decision: "confirmed", response: "Please bring the site plans." },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success, response.body
    data = response.parsed_body.fetch("data")
    assert_equal "confirmed", data.fetch("status")
    assert_equal "customer@example.com", data.dig("customer", "email")
    assert_equal "Please bring the site plans.", data.fetch("vendor_response")
    assert_not_nil appointment.reload.responded_at
    notification = appointment.vendor_appointment_notifications.find_by!(event_type: "confirmed")
    assert_equal "customer", notification.recipient_type
    assert_equal "customer@example.com", notification.recipient_email
  end

  test "a vendor owner can cancel an appointment and notify the customer with a reason" do
    appointment = create_appointment

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/cancel",
      params: { reason: "Technician unavailable due to an emergency." },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success, response.body
    data = response.parsed_body.fetch("data")
    assert_equal "cancelled", data.fetch("status")
    assert_equal "Technician unavailable due to an emergency.", data.fetch("cancellation_reason")
    assert_equal "vendor", appointment.reload.cancellation_initiator
    notification = appointment.vendor_appointment_notifications.find_by!(event_type: "cancelled")
    assert_equal "customer", notification.recipient_type
    assert_equal "customer@example.com", notification.recipient_email
    assert_not appointment.vendor_appointment_notifications.exists?(event_type: "customer_cancelled")
  end

  test "a vendor cannot cancel an appointment with an oversized reason" do
    appointment = create_appointment

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/cancel",
      params: { reason: "x" * 501 },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :unprocessable_entity
    assert_equal "requested", appointment.reload.status
    assert_nil appointment.cancellation_initiator
  end

  test "a user without vendor management access cannot cancel an appointment" do
    appointment = create_appointment

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/cancel",
      params: { reason: "No longer available." },
      headers: bearer_headers(access_token(@outsider)), as: :json

    assert_response :forbidden
    assert_equal "requested", appointment.reload.status
  end

  test "a customer can submit one rating and written feedback for a completed appointment" do
    appointment = create_appointment(user: @customer)
    appointment.update!(status: "completed", responded_at: Time.current)

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/feedback",
      params: { feedback: { rating: 5, feedback: "Excellent service and clear communication." } },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success, response.body
    assert_equal 5, appointment.reload.customer_rating
    assert_equal "Excellent service and clear communication.", appointment.customer_feedback
  end

  test "another customer cannot submit feedback for an appointment" do
    appointment = create_appointment(user: @customer)
    appointment.update!(status: "completed", responded_at: Time.current)

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/feedback",
      params: { feedback: { rating: 4, feedback: "Good." } },
      headers: bearer_headers(access_token(@outsider)), as: :json

    assert_response :not_found
    assert_nil appointment.reload.customer_rating
  end

  test "customers cannot submit feedback before completion or submit it twice" do
    appointment = create_appointment(user: @customer)
    headers = bearer_headers(access_token(@customer))
    path = "/api/v1/marketplace/customer/appointments/#{appointment.id}/feedback"
    params = { feedback: { rating: 4, feedback: "Good service." } }

    post path, params:, headers:, as: :json
    assert_response :conflict

    appointment.update!(status: "completed", responded_at: Time.current)
    post path, params:, headers:, as: :json
    assert_response :success
    post path, params:, headers:, as: :json
    assert_response :conflict
  end

  test "a vendor owner can publish one response to customer appointment feedback" do
    appointment = create_appointment(user: @customer)
    appointment.update!(status: "completed", responded_at: Time.current)
    appointment.submit_customer_feedback!(rating: 5, feedback: "Excellent service.")

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/feedback_response",
      params: { feedback_response: { response: "Thank you for choosing our team." } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success, response.body
    data = response.parsed_body.fetch("data")
    assert_equal "Thank you for choosing our team.", data.fetch("vendor_feedback_response")
    assert_not_nil data.fetch("vendor_feedback_responded_at")
    assert_equal "Thank you for choosing our team.", appointment.reload.vendor_feedback_response
  end

  test "vendor staff cannot respond to customer appointment feedback" do
    staff = create_user("staff")
    @vendor.vendor_memberships.create!(user: staff, role: "staff")
    appointment = create_appointment(user: @customer)
    appointment.update!(status: "completed", responded_at: Time.current)
    appointment.submit_customer_feedback!(rating: 4, feedback: "Good work.")

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/feedback_response",
      params: { feedback_response: { response: "Thank you." } },
      headers: bearer_headers(vendor_access_token(staff)), as: :json

    assert_response :forbidden
    assert_nil appointment.reload.vendor_feedback_response
  end

  test "a vendor cannot respond before feedback exists or respond twice" do
    appointment = create_appointment(user: @customer)
    appointment.update!(status: "completed", responded_at: Time.current)
    path = "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/feedback_response"
    headers = bearer_headers(vendor_access_token(@owner))
    params = { feedback_response: { response: "Thank you for the feedback." } }

    post path, params:, headers:, as: :json
    assert_response :conflict

    appointment.submit_customer_feedback!(rating: 5, feedback: "Excellent.")
    post path, params:, headers:, as: :json
    assert_response :success
    post path, params:, headers:, as: :json
    assert_response :conflict
  end

  test "a vendor owner can complete a confirmed appointment after its scheduled end" do
    appointment = create_appointment
    appointment.respond!(decision: "confirmed")

    travel_to appointment.starts_at + appointment.duration_minutes.minutes + 1.minute do
      post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/complete",
        headers: bearer_headers(vendor_access_token(@owner)), as: :json

      assert_response :success, response.body
      assert_equal "completed", response.parsed_body.dig("data", "status")
      assert_equal "completed", appointment.reload.status
      assert_not_nil appointment.responded_at
    end
  end

  test "a vendor cannot complete an appointment before its scheduled end" do
    appointment = create_appointment
    appointment.respond!(decision: "confirmed")

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/complete",
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :conflict
    assert_equal "confirmed", appointment.reload.status
  end

  test "vendor staff cannot complete appointments" do
    staff = create_user("staff")
    @vendor.vendor_memberships.create!(user: staff, role: "staff")
    appointment = create_appointment
    appointment.respond!(decision: "confirmed")

    travel_to appointment.starts_at + appointment.duration_minutes.minutes + 1.minute do
      post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/complete",
        headers: bearer_headers(vendor_access_token(staff)), as: :json

      assert_response :forbidden
      assert_equal "confirmed", appointment.reload.status
    end
  end

  test "staff cannot confirm or decline appointments" do
    staff = create_user("staff")
    @vendor.vendor_memberships.create!(user: staff, role: "staff")
    appointment = create_appointment

    post vendor_appointment_response_path(appointment),
      params: { decision: "confirmed" },
      headers: bearer_headers(vendor_access_token(staff)), as: :json

    assert_response :forbidden
    assert_equal "requested", appointment.reload.status
  end

  test "a customer can see and cancel only their own appointments" do
    appointment = create_appointment(user: @customer)
    other = create_appointment(user: @outsider, time: "11:00")

    get "/api/v1/marketplace/customer/appointments",
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success
    assert_equal [ appointment.id ], response.parsed_body.fetch("data").map { |item| item.fetch("id") }

    post "/api/v1/marketplace/customer/appointments/#{other.id}/cancel",
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :not_found
    assert_equal "requested", other.reload.status

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/cancel",
      params: { reason: "Found another service provider." },
      headers: bearer_headers(access_token(@customer)), as: :json
    assert_response :success
    assert_equal "cancelled", appointment.reload.status
    assert_equal "Found another service provider.", appointment.cancellation_reason
    assert_equal "Found another service provider.", response.parsed_body.dig("data", "cancellation_reason")
    assert_equal "customer", response.parsed_body.dig("data", "cancellation_initiator")
    notification = appointment.vendor_appointment_notifications.find_by!(event_type: "cancelled")
    assert_equal "customer@example.com", notification.recipient_email

    vendor_notification = appointment.vendor_appointment_notifications.find_by!(event_type: "customer_cancelled")
    assert_equal "vendor", vendor_notification.recipient_type
    assert_equal @owner.email, vendor_notification.recipient_email
  end

  test "a customer cancellation reason cannot exceed 500 characters" do
    appointment = create_appointment(user: @customer)

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/cancel",
      params: { reason: "x" * 501 },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :unprocessable_entity
    assert_equal "requested", appointment.reload.status
    assert_nil appointment.cancellation_reason
  end

  test "a customer can request a new time for their confirmed appointment" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/reschedule",
      params: { reschedule: { starts_at: appointment_time("13:00").iso8601, duration_minutes: 90 } },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success, response.body
    data = response.parsed_body.fetch("data")
    assert_equal appointment_time("10:00"), Time.iso8601(data.fetch("starts_at"))
    assert_equal appointment_time("13:00"), Time.iso8601(data.dig("reschedule_request", "starts_at"))
    assert_equal 90, data.dig("reschedule_request", "duration_minutes")
    assert_equal appointment_time("10:00"), appointment.reload.starts_at
  end

  test "a customer cannot reschedule another customer's appointment" do
    appointment = create_appointment(user: @outsider)
    appointment.respond!(decision: "confirmed")

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/reschedule",
      params: { reschedule: { starts_at: appointment_time("13:00").iso8601, duration_minutes: 60 } },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :not_found
    assert_nil appointment.reload.reschedule_requested_at
  end

  test "a customer cannot submit a second pending reschedule request" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")
    appointment.request_reschedule!(starts_at: appointment_time("13:00"), duration_minutes: 60)

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/reschedule",
      params: { reschedule: { starts_at: appointment_time("14:00").iso8601, duration_minutes: 60 } },
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :conflict
    assert_equal appointment_time("13:00"), appointment.reload.reschedule_requested_starts_at
  end

  test "a vendor owner can accept a valid reschedule request" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")
    appointment.request_reschedule!(starts_at: appointment_time("13:00"), duration_minutes: 90)

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/reschedule_response",
      params: { decision: "accepted" },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    assert_equal "confirmed", appointment.reload.status
    assert_equal appointment_time("13:00"), appointment.starts_at
    assert_equal 90, appointment.duration_minutes
    assert_nil appointment.reschedule_requested_at
  end

  test "a vendor owner can decline a reschedule without changing the confirmed booking" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")
    appointment.request_reschedule!(starts_at: appointment_time("13:00"), duration_minutes: 90)

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/reschedule_response",
      params: { decision: "declined" },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :success
    assert_equal "confirmed", appointment.reload.status
    assert_equal appointment_time("10:00"), appointment.starts_at
    assert_equal 60, appointment.duration_minutes
    assert_nil appointment.reschedule_requested_at
  end

  test "a reschedule request cannot overlap another appointment" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")
    create_appointment(user: @outsider, time: "14:00")

    assert_raises(ActiveRecord::RecordInvalid) do
      appointment.request_reschedule!(starts_at: appointment_time("14:00"), duration_minutes: 60)
    end
    assert_nil appointment.reload.reschedule_requested_at
  end

  test "cancelling an appointment clears its pending reschedule request" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")
    appointment.request_reschedule!(starts_at: appointment_time("13:00"), duration_minutes: 60)

    post "/api/v1/marketplace/customer/appointments/#{appointment.id}/cancel",
      headers: bearer_headers(access_token(@customer)), as: :json

    assert_response :success
    assert_equal "cancelled", appointment.reload.status
    assert_nil appointment.reschedule_requested_at
  end

  test "a reschedule request must fit vendor availability" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")

    assert_raises(ActiveRecord::RecordInvalid) do
      appointment.request_reschedule!(starts_at: appointment_time("18:00"), duration_minutes: 60)
    end
    assert_nil appointment.reload.reschedule_requested_at
  end

  test "staff cannot approve a reschedule request" do
    staff = create_user("staff")
    @vendor.vendor_memberships.create!(user: staff, role: "staff")
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")
    appointment.request_reschedule!(starts_at: appointment_time("13:00"), duration_minutes: 60)

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/reschedule_response",
      params: { decision: "accepted" },
      headers: bearer_headers(vendor_access_token(staff)), as: :json

    assert_response :forbidden
    assert appointment.reload.reschedule_requested_at.present?
  end

  test "an owner can manage weekly hours and calendar exceptions" do
    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/availability/rules",
      params: { rule: { weekday: (@date.wday + 1) % 7, starts_at: "08:00", ends_at: "12:00", active: true } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :created
    assert_equal 2, @vendor.vendor_availability_rules.count

    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/availability/exceptions",
      params: { exception: { exception_on: 5.days.from_now.to_date, available: false, note: "Public holiday" } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :created
    assert_equal "Public holiday", @vendor.vendor_availability_exceptions.sole.note
  end

  test "does not allow overlapping weekly availability windows" do
    post "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/availability/rules",
      params: { rule: { weekday: @date.wday, starts_at: "16:00", ends_at: "18:00", active: true } },
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :unprocessable_entity
    assert_equal 1, @vendor.vendor_availability_rules.count
  end

  test "a vendor member cannot manage another vendor's availability or appointments" do
    other_vendor = VendorBusiness.create!(
      business_name: "Other Vendor #{SecureRandom.hex(3)}",
      slug: "other-vendor-#{SecureRandom.hex(4)}",
      business_type: "sole_trader", country: @vendor.country,
      contact_email: "other-#{SecureRandom.hex(3)}@example.com",
      contact_phone: "+27123456780", status: "verified", verified_at: Time.current
    )

    get "/api/v1/marketplace/vendor_businesses/#{other_vendor.id}/availability",
      headers: bearer_headers(vendor_access_token(@owner)), as: :json

    assert_response :forbidden
  end

  test "a customer can export only their own upcoming appointments as an iCalendar file" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")
    create_appointment(user: @outsider, time: "11:00")

    get "/api/v1/marketplace/customer/appointments/calendar",
      headers: bearer_headers(access_token(@customer))

    assert_response :success
    assert_equal "text/calendar", response.media_type
    assert_match "attachment; filename=\"propakeep-appointments.ics\"", response.headers.fetch("Content-Disposition")
    assert_match "BEGIN:VCALENDAR", response.body
    assert_match "BEGIN:VEVENT", response.body
    assert_match "UID:vendor-appointment-#{appointment.id}@propakeep", response.body
    assert_match "STATUS:CONFIRMED", response.body
    refute_includes response.body, "outsider"
    refute_includes response.body, @customer.email
  end

  test "a customer cannot export another customer's appointment" do
    appointment = create_appointment(user: @outsider)
    appointment.respond!(decision: "confirmed")

    get "/api/v1/marketplace/customer/appointments/calendar",
      headers: bearer_headers(access_token(@customer))

    assert_response :success
    refute_includes response.body, "UID:vendor-appointment-#{appointment.id}@propakeep"
  end

  test "a vendor owner can export upcoming appointments with customer contact details" do
    appointment = create_appointment(user: @customer)
    appointment.respond!(decision: "confirmed")

    get "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/calendar",
      headers: bearer_headers(vendor_access_token(@owner))

    assert_response :success
    assert_match "BEGIN:VCALENDAR", response.body
    assert_match "UID:vendor-appointment-#{appointment.id}@propakeep", response.body
    assert_match "Customer: Alex Customer", response.body
    assert_match "Phone: +27111222333", response.body
    assert_match "LOCATION:#{@vendor.business_name}", response.body
  end

  test "vendor staff cannot export appointment calendars" do
    staff = create_user("staff")
    @vendor.vendor_memberships.create!(user: staff, role: "staff")

    get "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/calendar",
      headers: bearer_headers(vendor_access_token(staff))

    assert_response :forbidden
  end

  private

  def appointment_path
    "/api/v1/marketplace/vendors/#{@vendor.slug}/appointments"
  end

  def vendor_appointment_response_path(appointment)
    "/api/v1/marketplace/vendor_businesses/#{@vendor.id}/appointments/#{appointment.id}/respond"
  end

  def appointment_time(time)
    ActiveSupport::TimeZone[@vendor.time_zone].parse("#{@date} #{time}")
  end

  def valid_appointment
    {
      customer_name: "Alex Customer",
      customer_email: "customer@example.com",
      customer_phone: "+27111222333",
      subject: "Electrical inspection",
      message: "Please inspect the electrical installation.",
      starts_at: appointment_time("10:00").iso8601,
      duration_minutes: 60
    }
  end

  def create_appointment(user: nil, time: "10:00")
    @vendor.vendor_appointments.create!(valid_appointment.merge(user: user, starts_at: appointment_time(time).iso8601))
  end

  def create_user(prefix)
    @organization.users.create!(
      email: "#{prefix}-#{SecureRandom.hex(4)}@example.com",
      first_name: prefix.capitalize, last_name: "Appointment",
      password: "password123", email_verified_at: Time.current,
      organization_role: "member"
    )
  end

  def vendor_access_token(user)
    membership = @vendor.vendor_memberships.find_by!(user: user)

    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid,
        issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i,
        user_id: user.id,
        workspace: "vendor",
        vendor_business_id: @vendor.id,
        vendor_membership_id: membership.id
      },
      purpose: :access_token,
      expires_in: 24.hours
    )
  end

  def access_token(user)
    membership = user.membership_for(@organization)
    Rails.application.message_verifier(:authentication).generate(
      {
        token_id: SecureRandom.uuid, issued_at: Time.current.to_f,
        expires_at: 24.hours.from_now.to_i, user_id: user.id,
        organization_id: @organization.id, membership_id: membership.id,
        workspace: "management"
      },
      purpose: :access_token, expires_in: 24.hours
    )
  end

  def bearer_headers(token)
    { "Authorization" => "Bearer #{token}" }
  end

  def unique_code(length)
    Array.new(length) { ("A".."Z").to_a.sample }.join
  end
end
