require "test_helper"

class SafePdfUploadTest < ActiveSupport::TestCase
  test "accepts a structurally valid PDF" do
    assert SafePdfUpload.call(io: StringIO.new(valid_pdf))
  end

  test "rejects a PDF with a valid signature but invalid structure" do
    error = assert_raises(SafePdfUpload::Error) do
      SafePdfUpload.call(io: StringIO.new("%PDF-1.4\\nnot a valid PDF\\n%%EOF"))
    end

    assert_match(/malformed/, error.message)
  end

  private

  def valid_pdf
    objects = [
      "<< /Type /Catalog /Pages 2 0 R >>",
      "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
      "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << >> >>"
    ]
    pdf = "%PDF-1.4\\n".b
    offsets = objects.each_with_index.map do |object, index|
      offset = pdf.bytesize
      pdf << "#{index + 1} 0 obj\\n#{object}\\nendobj\\n"
      offset
    end
    xref_offset = pdf.bytesize
    pdf << "xref\\n0 4\\n0000000000 65535 f \\n"
    offsets.each { |offset| pdf << format("%010d 00000 n \\n", offset) }
    pdf << "trailer\\n<< /Size 4 /Root 1 0 R >>\\nstartxref\\n#{xref_offset}\\n%%EOF\\n"
    pdf
  end
end
