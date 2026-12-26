class VendorWorkOrderCustomerResponse < ApplicationRecord
  belongs_to :vendor_work_order
  belongs_to :user

  RESPONSE_TYPES = %w[confirmed issue_reported].freeze

  validates :response_type, inclusion: { in: RESPONSE_TYPES }
  validates :note, length: { maximum: 2_000 }
  validates :note, presence: true, if: :issue_reported?

  scope :chronological, -> { order(:created_at, :id) }

  def issue_reported?
    response_type == "issue_reported"
  end
end
