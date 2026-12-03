module Api
  module V1
    class UnitsController < PropertyResourcesController
      include PropertyManagerAuthorization

      def index
        render json: property.units.map { |unit| {
          id: unit.id,
          building_id: unit.building_id,
          unit_number: unit.unit_number,
          name: unit.name,
          unit_type: unit.unit_type,
          bedrooms: unit.bedrooms,
          bathrooms: unit.bathrooms,
          floor_area: unit.floor_area,
          status: unit.status,
          condition: unit.condition
        } }
      end

      def create
        return unless authorize_active_property_manager

        attributes = unit_params.to_h.symbolize_keys
        building = property.buildings.where(organization_id: current_organization.id).find(attributes.delete(:building_id))
        unit = Unit.new(attributes.merge(
          organization: current_organization,
          building: building,
          property: property
        ))

        if unit.save
          render json: unit_payload(unit), status: :created
        else
          render json: { errors: unit.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private

      def unit_params
        params.require(:unit).permit(
          :building_id, :unit_number, :name, :unit_type, :unit_subtype, :bedrooms, :bathrooms,
          :floor_area, :floor_number, :parking_spaces, :description, :condition, :status
        )
      end

      def unit_payload(unit)
        {
          id: unit.id,
          building_id: unit.building_id,
          unit_number: unit.unit_number,
          name: unit.name,
          unit_type: unit.unit_type,
          bedrooms: unit.bedrooms,
          bathrooms: unit.bathrooms,
          floor_area: unit.floor_area,
          status: unit.status,
          condition: unit.condition
        }
      end
    end
  end
end