module Api
  module V1
    class BuildingsController < PropertyResourcesController
      include PropertyManagerAuthorization

      def index
        render json: property.buildings.map { |building| {
          id: building.id,
          name: building.name,
          building_type: building.building_type,
          description: building.description,
          units_count: building.units.count
        } }
      end

      def create
        return unless authorize_active_property_manager

        building = property.buildings.new(building_params.merge(organization: current_organization))
        if building.save
          render json: building_payload(building), status: :created
        else
          render json: { errors: building.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private

      def building_params
        params.require(:building).permit(:name, :building_type, :description)
      end

      def building_payload(building)
        {
          id: building.id,
          name: building.name,
          building_type: building.building_type,
          description: building.description,
          units_count: 0
        }
      end
    end
  end
end