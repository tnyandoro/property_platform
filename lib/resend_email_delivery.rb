require "net/http"
require "json"
require "uri"

class ResendEmailDelivery
  API_ENDPOINT = URI("https://api.resend.com/emails")

  def initialize(settings = {})
    @settings = settings
  end

  def deliver!(mail)
    api_key = ENV.fetch("RESEND_API_KEY")
    from = mail[:from]&.decoded.to_s.strip
    raise "Email sender address is missing" if from.empty?

    payload = {
      from: from,
      to: mail.to,
      subject: mail.subject,
      text: mail.text_part&.decoded || mail.body.decoded
    }
    payload[:html] = mail.html_part.decoded if mail.html_part
    payload[:reply_to] = mail.reply_to if mail.reply_to.present?

    request = Net::HTTP::Post.new(API_ENDPOINT)
    request["Authorization"] = "Bearer #{api_key}"
    request["Content-Type"] = "application/json"
    request["Accept"] = "application/json"
    request["User-Agent"] = "Estate360/1.0"

    idempotency_key = mail["X-Resend-Idempotency-Key"]&.value
    request["Idempotency-Key"] = idempotency_key if idempotency_key.present?

    request.body = JSON.generate(payload)

    response = Net::HTTP.start(
      API_ENDPOINT.host,
      API_ENDPOINT.port,
      use_ssl: true,
      open_timeout: 5,
      read_timeout: 15,
      write_timeout: 15
    ) { |http| http.request(request) }

    unless response.is_a?(Net::HTTPSuccess)
      raise "Resend API returned HTTP #{response.code}: #{response.body.to_s[0, 500]}"
    end

    response
  end
end
