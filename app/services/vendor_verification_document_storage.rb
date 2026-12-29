require "digest"
require "net/http"
require "openssl"
require "socket"
require "stringio"
require "uri"

class VendorVerificationDocumentStorage
  class Error < StandardError; end

  MAX_DOWNLOAD_BYTES = VendorVerificationDocument::MAX_FILE_SIZE
  CONTENT_TYPES = {
    "application/pdf" => ["raw", "pdf"],
    "image/jpeg" => ["image", "jpg"],
    "image/png" => ["image", "png"]
  }.freeze

  def self.upload(file:, vendor_business:, application:)
    raise Error, "The verification document exceeds the 15 MB limit." if file.size.to_i > MAX_DOWNLOAD_BYTES
    raise Error, "The verification document is empty." if file.size.to_i <= 0

    file.tempfile.rewind
    detected_type = detect_content_type(file)
    resource_type, extension = CONTENT_TYPES.fetch(detected_type)

    safe_filename = sanitize_filename(file.original_filename)
    public_id = [
      "property_platform",
      Rails.env,
      "vendor_verification",
      vendor_business.id,
      application.id,
      SecureRandom.uuid
    ].join("/")
    public_id = "#{public_id}.#{extension}" if resource_type == "raw"

    file.tempfile.rewind
    response = Cloudinary::Uploader.upload(
      file.tempfile,
      public_id: public_id,
      resource_type: resource_type,
      type: "authenticated",
      overwrite: false,
      unique_filename: false,
      use_filename: false
    )

    asset_id = response_value(response, "asset_id")
    stored_public_id = response_value(response, "public_id")
    stored_resource_type = response_value(response, "resource_type")
    stored_type = response_value(response, "type")
    stored_bytes = response_value(response, "bytes").to_i

    unless asset_id.present? && stored_public_id == public_id &&
        stored_resource_type == resource_type && stored_type == "authenticated" &&
        stored_bytes.positive? && stored_bytes <= MAX_DOWNLOAD_BYTES
      destroy_asset(
        stored_public_id.presence || public_id,
        stored_resource_type.presence || resource_type,
        delivery_type: stored_type.presence || "upload"
      )
      raise Error, "Private document storage did not confirm the expected asset settings."
    end

    {
      asset_id: asset_id,
      asset_public_id: stored_public_id,
      resource_type: resource_type,
      original_filename: safe_filename,
      content_type: detected_type,
      byte_size: stored_bytes,
      checksum: Digest::SHA256.hexdigest(read_upload(file))
    }
  rescue CloudinaryException => error
    raise Error, "The verification document could not be stored securely: #{error.message}"
  ensure
    file.tempfile.rewind if file&.tempfile&.respond_to?(:rewind)
  end

  def self.download(document)
    format = CONTENT_TYPES.fetch(document.content_type).last
    url = Cloudinary::Utils.private_download_url(
      document.asset_public_id,
      format,
      resource_type: document.resource_type,
      type: "authenticated",
      attachment: true,
      expires_at: 2.minutes.from_now.to_i
    )

    uri = URI.parse(url)
    configured_prefix = Cloudinary.config.upload_prefix.presence || "https://api.cloudinary.com"
    allowed_host = URI.parse(configured_prefix).host
    expected_path = "/v1_1/#{Cloudinary.config.cloud_name}/#{document.resource_type}/download"

    unless uri.scheme == "https" && uri.host == allowed_host &&
        uri.port == 443 && uri.path == expected_path
      raise Error, "Cloudinary returned an unexpected private download endpoint."
    end

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_PEER
    http.open_timeout = 5
    http.read_timeout = 20

    bytes = +"".b
    response = http.request_get(uri.request_uri) do |remote_response|
      unless remote_response.is_a?(Net::HTTPSuccess)
        raise Error, "The private verification document could not be retrieved."
      end
      if remote_response["content-length"].to_i > MAX_DOWNLOAD_BYTES
        raise Error, "The retrieved verification document exceeds the permitted size."
      end

      remote_response.read_body do |chunk|
        bytes << chunk
        if bytes.bytesize > MAX_DOWNLOAD_BYTES
          raise Error, "The retrieved verification document exceeds the permitted size."
        end
      end
    end

    StringIO.new(bytes)
  rescue URI::InvalidURIError, OpenSSL::SSL::SSLError, Net::OpenTimeout, Net::ReadTimeout,
         SocketError, SystemCallError => error
    raise Error, "The private verification document could not be retrieved: #{error.class}"
  end

  def self.destroy(document)
    response = destroy_asset(document.asset_public_id, document.resource_type)
    result = response_value(response, "result")
    raise Error, "The private verification document could not be deleted." unless ["ok", "not_found", "not found"].include?(result.to_s)

    response
  rescue CloudinaryException
    raise Error, "The private verification document could not be deleted."
  end

  def self.destroy_asset(public_id, resource_type, delivery_type: "authenticated")
    Cloudinary::Uploader.destroy(
      public_id,
      resource_type: resource_type,
      type: delivery_type,
      invalidate: true
    )
  end

  def self.detect_content_type(file)
    signature = file.tempfile.read(8).to_s.b
    file.tempfile.rewind

    return "application/pdf" if signature.start_with?("%PDF-")
    return "image/jpeg" if signature.start_with?("\xFF\xD8\xFF".b)
    return "image/png" if signature.start_with?("\x89PNG\r\n\x1A\n".b)

    raise Error, "Only genuine PDF, JPEG, and PNG verification documents are accepted."
  end
  private_class_method :detect_content_type

  def self.read_upload(file)
    file.tempfile.rewind
    file.tempfile.read
  ensure
    file.tempfile.rewind
  end
  private_class_method :read_upload

  def self.sanitize_filename(filename)
    File.basename(filename.to_s.tr("\\\\", "/")).gsub(/[\u0000-\u001F\u007F]/, "_").first(180).presence || "verification-document"
  end
  private_class_method :sanitize_filename

  def self.response_value(response, key)
    response[key] || response[key.to_sym]
  end
  private_class_method :response_value
end
