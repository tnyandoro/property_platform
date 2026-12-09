require "test_helper"
require "vips"

class SafeDocumentUploadTest < ActiveSupport::TestCase
  test "decodes and sanitizes supported images" do
    file = uploaded_file(Vips::Image.black(3, 2).write_to_buffer(".png"), "image/png", "proof.png")

    result = SafeDocumentUpload.call(file: file, max_size: 1.megabyte)

    assert_equal "image/png", result.content_type
    assert_equal "proof.png", result.filename
    assert_equal 3, Vips::Image.new_from_buffer(result.io.string, "").width
  end

  test "rejects content whose bytes do not match a declared image type" do
    file = uploaded_file("not an image", "image/png", "spoofed.png")

    assert_raises(SafeDocumentUpload::Error) do
      SafeDocumentUpload.call(file: file, max_size: 1.megabyte)
    end
  end

  test "rejects malformed PDFs even when their extension and MIME type look valid" do
    file = uploaded_file("%PDF-1.4\\nnot a PDF\\n%%EOF", "application/pdf", "fake.pdf")

    assert_raises(SafePdfUpload::Error) do
      SafeDocumentUpload.call(file: file, max_size: 1.megabyte)
    end
  end

  test "rejects unsupported file contents" do
    file = uploaded_file("plain text", "text/plain", "notes.txt")

    assert_raises(SafeDocumentUpload::Error) do
      SafeDocumentUpload.call(file: file, max_size: 1.megabyte)
    end
  end

  private

  def uploaded_file(contents, content_type, filename)
    tempfile = Tempfile.new([ "safe-document", File.extname(filename) ])
    tempfile.binmode
    tempfile.write(contents)
    tempfile.rewind
    Rack::Test::UploadedFile.new(tempfile, content_type, true, original_filename: filename)
  end
end
