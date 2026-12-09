class SafeDocumentUpload
  class Error < StandardError; end

  Result = Struct.new(:io, :filename, :content_type, :byte_size, keyword_init: true)

  IMAGE_TYPES = %w[image/jpeg image/png image/webp].freeze
  OFFICE_TYPES = %w[
    application/msword
    application/vnd.openxmlformats-officedocument.wordprocessingml.document
  ].freeze
  ALLOWED_TYPES = ([ "application/pdf" ] + IMAGE_TYPES + OFFICE_TYPES).freeze

  def self.call(file:, max_size:)
    new(file: file, max_size: max_size).call
  end

  def initialize(file:, max_size:)
    @file = file
    @max_size = max_size
  end

  def call
    raise Error, "Document must be #{max_size / 1.megabyte} MiB or smaller." if file.size > max_size

    detected_type = Marcel::MimeType.for(file.tempfile, declared_type: nil)
    raise Error, "Unsupported document file type." unless ALLOWED_TYPES.include?(detected_type)

    if IMAGE_TYPES.include?(detected_type)
      image = SafeImageUpload.call(file: file, allowed_types: IMAGE_TYPES, max_size: max_size)
      return Result.new(
        io: image.io,
        filename: image.filename,
        content_type: image.content_type,
        byte_size: image.byte_size
      )
    end

    if detected_type == "application/pdf"
      SafePdfUpload.call(io: file.tempfile)
    end

    file.tempfile.rewind
    Result.new(
      io: file,
      filename: file.original_filename,
      content_type: detected_type,
      byte_size: file.size
    )
  ensure
    file.tempfile.rewind
  end

  private

  attr_reader :file, :max_size
end
