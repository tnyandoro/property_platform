require "test_helper"
require_relative "../../db/seeds/marketplace_reference_data"

class MarketplaceReferenceDataSeederTest < ActiveSupport::TestCase
  test "seeds the initial South African and Zimbabwean reference data" do
    Marketplace::ReferenceDataSeeder.call

    south_africa = Country.find_by!(iso_code: "ZA")
    zimbabwe = Country.find_by!(iso_code: "ZW")

    assert_equal "ZAR", south_africa.default_currency.code
    assert_equal "USD", zimbabwe.default_currency.code
    assert south_africa.supports_currency?("ZAR")
    assert zimbabwe.supports_currency?("USD")
  end

  test "can be run repeatedly without creating duplicate records" do
    2.times { Marketplace::ReferenceDataSeeder.call }

    assert_equal 2, Currency.where(code: %w[ZAR USD]).count
    assert_equal 2, Country.where(iso_code: %w[ZA ZW]).count
    assert_equal 2, CountryCurrency.joins(:country).where(countries: { iso_code: %w[ZA ZW] }).count
  end

  test "does not silently overwrite an existing currency with conflicting details" do
    Currency.create!(code: "ZAR", name: "Conflicting Name", symbol: "R")

    error = assert_raises(RuntimeError) { Marketplace::ReferenceDataSeeder.call }

    assert_includes error.message, "conflicting attributes"
  end
end
