class ServiceCategory < ApplicationRecord
  belongs_to :parent,
             class_name: "ServiceCategory",
             optional: true,
             inverse_of: :subcategories

  has_many :subcategories,
           class_name: "ServiceCategory",
           foreign_key: :parent_id,
           inverse_of: :parent,
           dependent: :restrict_with_error
  has_many :vendor_service_categories, dependent: :restrict_with_error
  has_many :vendor_businesses, through: :vendor_service_categories

  validates :name, presence: true
  validates :slug,
            presence: true,
            uniqueness: true,
            format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/ }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  validate :parent_cannot_be_self
  validate :parent_cannot_create_cycle

  scope :active, -> { where(active: true) }
  scope :top_level, -> { where(parent_id: nil) }
  scope :ordered, -> { order(:position, :name) }

  private

  def parent_cannot_be_self
    return unless parent_id.present? && parent_id == id

    errors.add(:parent, "cannot be the category itself")
  end

  def parent_cannot_create_cycle
    return unless parent

    ancestor = parent

    while ancestor
      if ancestor.id == id
        errors.add(:parent, "cannot create a category hierarchy cycle")
        break
      end

      ancestor = ancestor.parent
    end
  end
end
