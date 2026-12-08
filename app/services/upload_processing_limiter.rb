# Bounds expensive image/PDF work within each Puma process.
# Requests beyond the small in-flight budget fail fast instead of accumulating
# memory-heavy decodes or qpdf subprocesses on Puma threads.
class UploadProcessingLimiter
  class Busy < StandardError; end

  MAX_CONCURRENT = 2
  SLOTS = SizedQueue.new(MAX_CONCURRENT).tap do |queue|
    MAX_CONCURRENT.times { queue << true }
  end

  def self.with_slot
    acquired = false
    begin
      SLOTS.pop(true)
      acquired = true
    rescue ThreadError
      raise Busy, "Upload processing is busy. Please retry shortly."
    end

    yield
  ensure
    SLOTS << true if acquired
  end
end
