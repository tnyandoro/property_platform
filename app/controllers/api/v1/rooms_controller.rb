module Api
  module V1
    class RoomsController < PropertyResourcesController
      include PropertyManagerAuthorization

      def index
        render json: property.rooms.order(:created_at).map { |room| room_payload(room) }
      end

      def create
        return unless authorize_active_property_manager

        attributes = room_params.to_h.symbolize_keys
        building = property.buildings.find(attributes.delete(:building_id))
        unit_id = attributes.delete(:unit_id)

        room = nil
        ActiveRecord::Base.transaction do
          unit = if unit_id.present?
            property.units.find(unit_id)
          else
            Unit.create!(
              organization: current_organization,
              property: property,
              building: building,
              unit_number: "1",
              name: building.name,
              unit_type: property.property_type == "commercial" ? "commercial" : "residential",
              bedrooms: 0,
              bathrooms: 0
            )
          end

          unless unit.building_id == building.id
            raise ActiveRecord::Rollback
          end

          room = Room.new(attributes.merge(
            organization: current_organization,
            property: property,
            building: building,
            unit: unit
          ))
          raise ActiveRecord::Rollback unless room.save
        end

        if room&.persisted?
          render json: room_payload(room), status: :created
        elsif unit_id.present? && property.units.exists?(id: unit_id, building_id: building.id) == false
          render json: {
            error: "The selected unit does not belong to the selected building."
          }, status: :unprocessable_entity
        else
          render json: { errors: room&.errors&.full_messages || ["The room could not be created."] }, status: :unprocessable_entity
        end
      rescue ActiveRecord::RecordInvalid => error
        render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
      end

      def update
        return unless authorize_active_property_manager

        room = property.rooms.find(params[:room_id])
        if room.update(room_update_params)
          render json: room_payload(room)
        else
          render json: { errors: room.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private

      def room_update_params
        params.require(:room).permit(:room_name, :room_type, :floor_number, :floor_area, :description)
      end

      def room_params
        params.require(:room).permit(
          :building_id,
          :unit_id,
          :room_name,
          :room_type,
          :floor_number,
          :floor_area,
          :description
        )
      end

      def room_payload(room)
        {
          id: room.id,
          property_id: room.property_id,
          building_id: room.building_id,
          unit_id: room.unit_id,
          room_name: room.room_name,
          room_type: room.room_type,
          floor_number: room.floor_number,
          floor_area: room.floor_area,
          description: room.description,
          status: room.status,
          condition: room.condition
        }
      end
    end
  end
end
