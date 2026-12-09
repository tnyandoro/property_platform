require "net/http"
require "openssl"
require "json"
require "uri"

class ResendDeliveryMethod
  class DeliveryError < StandardError; end
  class TransientDeliveryError < DeliveryError; end
  class PermanentDeliveryError < DeliveryError; end

  ENDPOINT = URI("https://api.resend.com/emails")

  def initialize(settings = {})
    @api_key = settings[:api_key] || -> { ENV["RESEND_API_KEY"] }
    @http_start = settings[:http_start] || Net::HTTP.method(:start)
  end

  def deliver!(mail)
    api_key = @api_key.respond_to?(:call) ? @api_key.call : @api_key
    raise PermanentDeliveryError, "RESEND_API_KEY is not configured" if api_key.blank?

    idempotency_key = mail["X-Resend-Idempotency-Key"]&.value
    raise PermanentDeliveryError, "A Resend idempotency key is required" if idempotency_key.blank?

    payload = {
      from: mail.from&.first,
      to: mail.to,
      subject: mail.subject
    }
    text = mail.text_part ? mail.text_part.body.decoded : (mail.multipart? ? nil : mail.body.decoded)
    html = mail.html_part&.body&.decoded
    payload[:text] = text if text.present?
    payload[:html] = html if html.present?

    request = Net::HTTP::Post.new(ENDPOINT)
    request["Authorization"] = "Bearer #{api_key}"
    request["Content-Type"] = "application/json"
    request["Idempotency-Key"] = idempotency_key
    request.body = JSON.generate(payload)

    response = @http_start.call(
      ENDPOINT.host,
      ENDPOINT.port,
      use_ssl: true,
      open_timeout: 5,
      read_timeout: 15
    ) { |http| http.request(request) }

    unless response.is_a?(Net::HTTPSuccess)
      error_class = [408, 409, 425, 429].include?(response.code.to_i) || response.code.to_i >= 500 ?
        TransientDeliveryError : PermanentDeliveryError
      raise error_class, "Resend API returned HTTP #{response.code}: #{response.body.to_s.truncate(500)}"
    end

    mail
  rescue Timeout::Error, SocketError, IOError, SystemCallError,
       OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::ProtocolError => error
    raise TransientDeliveryError, error.message
  end
end
