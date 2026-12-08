require "open3"
require "tempfile"
require "timeout"

class SafePdfUpload
  class Error < StandardError; end

  MAX_RUNTIME_SECONDS = 5

  def self.call(io:)
    new(io: io).call
  end

  def initialize(io:)
    @io = io
  end

  def call
    tempfile = Tempfile.new(["propakeep-pdf-", ".pdf"])
    tempfile.binmode
    io.rewind
    IO.copy_stream(io, tempfile)
    tempfile.flush

    _stdout, _stderr, status = Timeout.timeout(MAX_RUNTIME_SECONDS) do
      Open3.capture3("qpdf", "--check", tempfile.path)
    end

    raise Error, "PDF is malformed or cannot be safely parsed." unless status.success?

    true
  rescue Errno::ENOENT
    raise Error, "PDF validation is unavailable."
  rescue Timeout::Error
    raise Error, "PDF validation timed out."
  ensure
    io.rewind
    tempfile&.close!
  end

  private

  attr_reader :io
end
