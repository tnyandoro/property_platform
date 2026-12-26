
# Marketplace service categories are platform-wide reference data.
module Marketplace
  class ServiceCategorySeeder
    CATEGORIES = [
      {
        name: "Electrical services",
        slug: "electrical-services",
        description: "Electrical installations, repairs, inspections and maintenance."
      },
      {
        name: "Plumbing",
        slug: "plumbing",
        description: "Plumbing installations, repairs, drainage and water systems."
      },
      {
        name: "Solar installation",
        slug: "solar-installation",
        description: "Solar panels, inverters, batteries and solar system maintenance."
      },
      {
        name: "Carpentry",
        slug: "carpentry",
        description: "Woodwork, cabinetry, furniture and carpentry repairs."
      },
      {
        name: "Tiling",
        slug: "tiling",
        description: "Floor and wall tiling, repairs and installation."
      },
      {
        name: "Landscaping",
        slug: "landscaping",
        description: "Garden design, landscaping, lawn care and outdoor maintenance."
      },
      {
        name: "Interior design",
        slug: "interior-design",
        description: "Interior planning, decoration and space design."
      },
      {
        name: "Painting and maintenance",
        slug: "painting-and-maintenance",
        description: "Residential and commercial painting and general property maintenance."
      },
      {
        name: "Internet installation and connectivity",
        slug: "internet-installation-and-connectivity",
        description: "Internet installations, networking, Wi-Fi and connectivity services."
      },
      {
        name: "Childcare and childminding",
        slug: "childcare-and-childminding",
        description: "Babysitting, childminding and other childcare services."
      },
      {
        name: "Domestic cleaning and maid services",
        slug: "domestic-cleaning-and-maid-services",
        description: "Housekeeping, domestic cleaning, laundry and household assistance."
      }
    ].freeze

    def self.call
      new.call
    end

    def call
      ActiveRecord::Base.transaction do
        CATEGORIES.each_with_index do |attributes, index|
          category = ServiceCategory.find_or_create_by!(slug: attributes.fetch(:slug)) do |record|
            record.assign_attributes(
              attributes.merge(position: index + 1, active: true)
            )
          end

          verify_attributes!(
            category,
            attributes.merge(position: index + 1, active: true, parent_id: nil)
          )
        end
      end
    end

    private

    def verify_attributes!(record, expected)
      mismatches = expected.each_with_object([]) do |(attribute, value), result|
        result << attribute unless record.public_send(attribute) == value
      end

      return if mismatches.empty?

      raise "Service category #{record.slug} already exists with conflicting attributes: #{mismatches.join(', ')}"
    end
  end
end
