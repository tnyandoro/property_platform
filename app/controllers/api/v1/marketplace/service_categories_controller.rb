module Api
  module V1
    module Marketplace
      class ServiceCategoriesController < Api::V1::ApplicationController
        skip_before_action :authenticate_user!
        skip_before_action :require_management_workspace!

        def index
          categories = ServiceCategory.active.top_level.ordered.includes(:subcategories)

          render json: categories.map { |category| serialize_category(category) }
        end

        private

        def serialize_category(category)
          {
            id: category.id,
            name: category.name,
            slug: category.slug,
            description: category.description,
            position: category.position,
            subcategories: category.subcategories
                               .select(&:active?)
                               .sort_by { |subcategory| [ subcategory.position, subcategory.name ] }
                               .map { |subcategory| serialize_category(subcategory) }
          }
        end
      end
    end
  end
end
