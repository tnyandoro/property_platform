require "net/http"
require "json"
require "uri"

module Linkwa
  class Client
    class Error < StandardError
      attr_reader :status

      def initialize(message, status: nil)
        super(message)
        @status = status
      end
    end

    SANDBOX_URL = "https://sandbox.linkwa.co.zw/api/v1/third-party"
    LIVE_URL = "https://linkwa.co.zw/api/v1/third-party"

    API_HOSTS = %w[
      sandbox.linkwa.co.zw
      linkwa.co.zw
    ].freeze

    API_PATH = "/api/v1/third-party"

    def initialize(api_key: ENV["LINKWA_API_KEY"], base_url: ENV["LINKWA_BASE_URL"])
      raise Error, "Linkwa API key is not configured" if api_key.blank?

      @base_url = validate_base_url!(
        base_url.presence || (Rails.env.production? ? LIVE_URL : SANDBOX_URL)
      )
      @api_key = api_key
    end

    private

    def validate_base_url!(value)
      uri = URI.parse(value)

      valid = uri.is_a?(URI::HTTPS) &&
        API_HOSTS.include?(uri.host) &&
        uri.port == 443 &&
        uri.userinfo.nil? &&
        uri.query.nil? &&
        uri.fragment.nil? &&
        [API_PATH, "#{API_PATH}/"].include?(uri.path)

      raise Error, "Invalid Linkwa API base URL" unless valid

      uri.to_s.chomp("/")
    rescue URI::InvalidURIError
      raise Error, "Invalid Linkwa API base URL"
    end

    public

    def create_payment_link(amount_cents:, plan_name:, description:, return_url:, email: nil, phone: nil)
      amount = BigDecimal(amount_cents.to_s) / 100
      payload = {
        amount: amount.to_s("F"),
        currency_code: "USD",
        payment_link_name: plan_name,
        description: description,
        return_url: return_url,
        stock: 1,
        required_contact_fields: [],
        skip_contact_step: true
      }
      contact = {}
      contact[:email] = email if email.present?
      contact[:phone_number] = phone if phone.present?
      payload[:autofill_contact_details] = contact if contact.any?

      request(:post, "/payment-links", payload)
    end

    def payment_status(short_url:, payment_reference:)
      segments = [short_url, payment_reference]

      unless segments.all? { |value| value.to_s.match?(/\A[A-Za-z0-9._~-]+\z/) }
        raise Error, "Invalid Linkwa payment lookup value"
      end

      path = "/payment-links/#{short_url}/payments/#{payment_reference}/status"
      request(:get, path)
    end

    private

    def request(method, path, payload = nil)
      uri = URI.join(@base_url.chomp("/") + "/", path.delete_prefix("/"))
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 5
      http.read_timeout = 15

      req = method == :post ? Net::HTTP::Post.new(uri) : Net::HTTP::Get.new(uri)
      req["Authorization"] = "Bearer #{@api_key}"
      req["Content-Type"] = "application/json"
      req["Accept"] = "application/json"
      req.body = JSON.generate(payload) if payload

      response = http.request(req)
      body = JSON.parse(response.body)
      unless response.is_a?(Net::HTTPSuccess)
        raise Error.new(body["message"].presence || "Linkwa request failed", status: response.code.to_i)
      end

      body
    rescue JSON::ParserError
      raise Error.new("Linkwa returned an invalid response")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, IOError => error
      raise Error.new("Linkwa is temporarily unavailable: #{error.class}")
    end
  end
end
