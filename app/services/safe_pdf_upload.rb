require "open3"
require "tempfile"
require "timeout"

class SafePdfUpload
  class Error < StandardError; end

  MAX_RUNTIME_SECONDS = 5
  MAX_SIZE_BYTES = 10 * 1024 * 1024
  COPY_CHUNK_BYTES = 64 * 1024

  def self.call(io:)
    new(io: io).call
  end

  def initialize(io:)
    @io = io
  end

  def call
    tempfile = Tempfile.new([ "propakeep-pdf-", ".pdf" ])
    tempfile.binmode
    copy_with_size_limit!(tempfile)
    tempfile.flush

    UploadProcessingLimiter.with_slot do
      status = validate_with_qpdf(tempfile.path)
      raise Error, "PDF is malformed or cannot be safely parsed." unless status.success?
    end

    true
  rescue UploadProcessingLimiter::Busy => error
    raise Error, error.message
  rescue Errno::ENOENT
    raise Error, "PDF validation is unavailable."
  ensure
    io.rewind
    tempfile&.close!
  end

  private

  attr_reader :io

  def copy_with_size_limit!(destination)
    io.rewind
    copied = 0

    while (chunk = io.read(COPY_CHUNK_BYTES))
      copied += chunk.bytesize
      raise Error, "PDF must be 10 MiB or smaller." if copied > MAX_SIZE_BYTES

      destination.write(chunk)
    end
  end

  def validate_with_qpdf(path)
    Open3.popen3("qpdf", "--check", path, pgroup: true) do |stdin, stdout, stderr, wait_thread|
      stdin.close
      output_readers = [ stdout, stderr ].map { |stream| Thread.new { stream.read } }

      begin
        Timeout.timeout(MAX_RUNTIME_SECONDS) { wait_thread.value }
      rescue Timeout::Error
        terminate_process_group(wait_thread)
        raise Error, "PDF validation timed out."
      ensure
        output_readers.each(&:join)
      end
    end
  end

  def terminate_process_group(wait_thread)
    Process.kill("TERM", -wait_thread.pid)
    wait_thread.join(1)
    return unless wait_thread.alive?

    Process.kill("KILL", -wait_thread.pid)
    wait_thread.join
  rescue Errno::ESRCH
    wait_thread.join
  end
end
