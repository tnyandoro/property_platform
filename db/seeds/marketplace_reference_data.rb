# Marketplace reference data is intentionally separate from demo application seeds.
module Marketplace
  class ReferenceDataSeeder
    CURRENCIES = [
      { code: "ZAR", name: "South African Rand", symbol: "R", decimal_places: 2, active: true },
      { code: "USD", name: "United States Dollar", symbol: "$", decimal_places: 2, active: true }
    ].freeze

    COUNTRIES = [
      { iso_code: "ZA", name: "South Africa", phone_calling_code: "+27", currency_code: "ZAR", active: true },
      { iso_code: "ZW", name: "Zimbabwe", phone_calling_code: "+263", currency_code: "USD", active: true }
    ].freeze

    def self.call
      new.call
    end

    def call
      ActiveRecord::Base.transaction do
        currencies = seed_currencies
        seed_countries(currencies)
      end
    end

    private

    def seed_currencies
      CURRENCIES.each_with_object({}) do |attributes, result|
        currency = Currency.find_or_create_by!(code: attributes.fetch(:code)) do |record|
          record.assign_attributes(attributes)
        end

        verify_attributes!(currency, attributes.except(:code), "Currency #{attributes.fetch(:code)}")
        result[currency.code] = currency
      end
    end

    def seed_countries(currencies)
      COUNTRIES.each do |attributes|
        currency = currencies.fetch(attributes.fetch(:currency_code))
        country_attributes = attributes.except(:currency_code).merge(default_currency: currency)
        country = Country.find_or_create_by!(iso_code: attributes.fetch(:iso_code)) do |record|
          record.assign_attributes(country_attributes)
        end

        verify_attributes!(country, country_attributes.except(:default_currency), "Country #{attributes.fetch(:iso_code)}")
        unless country.default_currency_id == currency.id
          raise "Country #{country.iso_code} has a different configured default currency"
        end

        relationship = CountryCurrency.find_or_create_by!(country: country, currency: currency) do |record|
          record.assign_attributes(is_default: true, active: true)
        end

        unless relationship.is_default? && relationship.active?
          raise "Default currency relationship for #{country.iso_code} must be active and marked as default"
        end
      end
    end

    def verify_attributes!(record, expected, label)
      mismatches = expected.each_with_object([]) do |(attribute, value), result|
        result << attribute unless record.public_send(attribute) == value
      end

      return if mismatches.empty?

      raise "#{label} already exists with conflicting attributes: #{mismatches.join(', ')}"
    end
  end
end
