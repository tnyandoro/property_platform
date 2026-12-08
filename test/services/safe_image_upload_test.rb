require "test_helper"
require "vips"

class SafeImageUploadTest < ActiveSupport::TestCase
  test "decodes and re-encodes a supported image before storage" do
    upload = uploaded_file(Vips::Image.black(2, 2).write_to_buffer(".png"), "image/png", "evidence.png")

    result = SafeImageUpload.call(
      file: upload,
      allowed_types: PropertyPhoto::PHOTO_TYPES,
      max_size: 1.megabyte
    )

    assert_equal "image/png", result.content_type
    assert_equal "evidence.png", result.filename
    assert_operator result.byte_size, :>, 0
    assert_equal 2, Vips::Image.new_from_buffer(result.io.string, "").width
    assert_equal 2, Vips::Image.new_from_buffer(result.io.string, "").height
  end

  test "rejects a file with an image signature that cannot be decoded" do
    fake_png = [ 137, 80, 78, 71, 13, 10, 26, 10 ].pack("C*") + "not a real PNG"
    upload = uploaded_file(fake_png, "image/png", "spoofed.png")

    assert_raises(SafeImageUpload::Error) do
      SafeImageUpload.call(
        file: upload,
        allowed_types: PropertyPhoto::PHOTO_TYPES,
        max_size: 1.megabyte
      )
    end
  end

  test "rejects images exceeding the configured pixel limit" do
    upload = uploaded_file(Vips::Image.black(2, 2).write_to_buffer(".png"), "image/png", "large.png")

    error = assert_raises(SafeImageUpload::Error) do
      SafeImageUpload.call(
        file: upload,
        allowed_types: PropertyPhoto::PHOTO_TYPES,
        max_size: 1.megabyte,
        max_pixels: 3
      )
    end

    assert_match "dimensions", error.message
  end

  private

  def uploaded_file(contents, content_type, filename)
    tempfile = Tempfile.new([ "safe-image", File.extname(filename) ])
    tempfile.binmode
    tempfile.write(contents)
    tempfile.rewind
    Rack::Test::UploadedFile.new(tempfile, content_type, true, original_filename: filename)
  end
end
