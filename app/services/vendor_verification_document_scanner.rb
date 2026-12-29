require "socket"
require "timeout"

class VendorVerificationDocumentScanner
  class Unavailable < StandardError; end
  class ScanError < StandardError; end

  CHUNK_SIZE = 1.megabyte
  SCAN_TIMEOUT_SECONDS = 45

  def self.call(document)
    io = VendorVerificationDocumentStorage.download(document)
    result = scan_with_clamav(io)

    application = document.vendor_verification_application
    business = application.vendor_business

    business.with_lock do
      application.lock!
      document.lock!

      return document.reload unless application.status == "draft" && document.scan_status == "pending"

      document.update!(scan_status: result)
    end

    document.reload
  ensure
    io&.close
  end

  def self.scan_with_clamav(io)
    host = ENV["CLAMAV_HOST"].to_s.strip
    port = Integer(ENV.fetch("CLAMAV_PORT", "3310"), 10)
    raise Unavailable, "CLAMAV_HOST is not configured" if host.blank?

    response = Timeout.timeout(SCAN_TIMEOUT_SECONDS) do
      Socket.tcp(host, port, connect_timeout: 5) do |socket|
        socket.write("zINSTREAM\0")
        io.rewind
        while (chunk = io.read(CHUNK_SIZE))
          socket.write([chunk.bytesize].pack("N"))
          socket.write(chunk)
        end
        socket.write([0].pack("N"))
        socket.gets("\0").to_s
      end
    end

    return "clean" if response.include?("OK")
    return "rejected" if response.include?("FOUND")

    raise ScanError, "ClamAV returned an unrecognised scan response"
  rescue Timeout::Error, SocketError, SystemCallError, IOError, EOFError => error
    raise Unavailable, "ClamAV is unavailable: #{error.class}"
  end
  private_class_method :scan_with_clamav
end
