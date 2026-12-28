require "test_helper"

class CountryTest < ActiveSupport::TestCase
  setup do
    @zar = Currency.create!(code: "ZAR", name: "South African Rand", symbol: "R")
    @usd = Currency.create!(code: "USD", name: "United States Dollar", symbol: "$")

    @south_africa = Country.create!(
      iso_code: "ZA",
      name: "South Africa",
      phone_calling_code: "+27",
      default_currency: @zar
    )
    @zimbabwe = Country.create!(
      iso_code: "ZW",
      name: "Zimbabwe",
      phone_calling_code: "+263",
      default_currency: @usd
    )

    CountryCurrency.create!(country: @south_africa, currency: @zar, is_default: true)
    CountryCurrency.create!(country: @zimbabwe, currency: @usd, is_default: true)
  end

  test "uses each country's configured default currency" do
    assert_equal "ZAR", @south_africa.default_currency.code
    assert_equal "USD", @zimbabwe.default_currency.code
    assert_equal "+27", @south_africa.phone_calling_code
    assert_equal "+263", @zimbabwe.phone_calling_code
  end

  test "supports additional currencies without changing the default currency" do
    @south_africa.country_currencies.create!(currency: @usd, is_default: false)

    assert @south_africa.supports_currency?("USD")
    assert_equal "ZAR", @south_africa.reload.default_currency.code
  end

  test "rejects a default country currency relationship that conflicts with country default" do
    relationship = CountryCurrency.new(country: @south_africa, currency: @usd, is_default: true)

    assert_not relationship.valid?
    assert relationship.errors[:currency].any?
  end

  test "rejects malformed country codes and calling codes" do
    country = Country.new(
      iso_code: "ZAA",
      name: "Invalid",
      phone_calling_code: "27",
      default_currency: @zar
    )

    assert_not country.valid?
    assert country.errors[:iso_code].any?
    assert country.errors[:phone_calling_code].any?
  end
end
