require "vips"
require "stringio"

class SafeImageUpload
  class Error < StandardError; end

  Result = Struct.new(:io, :content_type, :filename, :byte_size, keyword_init: true)

  FORMATS = {
    "image/jpeg" => [ ".jpg", ".jpg" ],
    "image/png" => [ ".png", ".png" ],
    "image/webp" => [ ".webp", ".webp" ]
  }.freeze

  def self.call(file:, allowed_types:, max_size:, max_pixels: 25_000_000, max_dimension: 10_000)
    new(
      file: file,
      allowed_types: allowed_types,
      max_size: max_size,
      max_pixels: max_pixels,
      max_dimension: max_dimension
    ).call
  end

  def initialize(file:, allowed_types:, max_size:, max_pixels:, max_dimension:)
    @file = file
    @allowed_types = allowed_types
    @max_size = max_size
    @max_pixels = max_pixels
    @max_dimension = max_dimension
  end

  def call
    raise Error, "Image must be #{@max_size / 1.megabyte} MiB or smaller." if file.size > max_size

    UploadProcessingLimiter.with_slot do
      process_image
    end
  rescue UploadProcessingLimiter::Busy => error
    raise Error, error.message
  rescue Vips::Error, ArgumentError
    raise Error, "Image is malformed or cannot be safely decoded."
  ensure
    file.tempfile.rewind
  end

  private

  attr_reader :file, :allowed_types, :max_size, :max_pixels, :max_dimension

  def process_image
    content_type = Marcel::MimeType.for(file.tempfile, declared_type: nil)
    format = FORMATS[content_type]
    raise Error, "Unsupported image file type." unless format && allowed_types.include?(content_type)

    image = Vips::Image.new_from_file(file.tempfile.path, access: :sequential, fail_on: :error)
    validate_dimensions!(image)

    suffix, extension = format
    options = { strip: true }
    options[:Q] = 85 if content_type.in?(%w[image/jpeg image/webp])
    sanitized = image.write_to_buffer(suffix, **options)
    raise Error, "Processed image exceeds the upload size limit." if sanitized.bytesize > max_size

    basename = File.basename(file.original_filename.to_s, ".*").presence || "upload"
    Result.new(
      io: StringIO.new(sanitized),
      content_type: content_type,
      filename: "#{basename}#{extension}",
      byte_size: sanitized.bytesize
    )
  end

  def validate_dimensions!(image)
    width = image.width
    height = image.height

    if width <= 0 || height <= 0 || width > max_dimension || height > max_dimension ||
        width * height > max_pixels
      raise Error, "Image dimensions exceed the allowed limits."
    end
  end
end
