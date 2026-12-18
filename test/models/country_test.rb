require "test_helper"

class CountryTest < ActiveSupport::TestCase
  test "seeds South Africa and Zimbabwe with their initial default currencies" do
    south_africa = Country.find_by!(iso_code: "ZA")
    zimbabwe = Country.find_by!(iso_code: "ZW")

    assert_equal "ZAR", south_africa.default_currency.code
    assert_equal "USD", zimbabwe.default_currency.code
    assert_equal "+27", south_africa.phone_calling_code
    assert_equal "+263", zimbabwe.phone_calling_code
  end

  test "supports additional currencies without changing the default currency" do
    south_africa = Country.find_by!(iso_code: "ZA")
    usd = Currency.find_by!(code: "USD")

    south_africa.country_currencies.create!(currency: usd, is_default: false)

    assert south_africa.supports_currency?("USD")
    assert_equal "ZAR", south_africa.reload.default_currency.code
  end

  test "rejects a default country currency relationship that conflicts with country default" do
    south_africa = Country.find_by!(iso_code: "ZA")
    usd = Currency.find_by!(code: "USD")
    relationship = CountryCurrency.new(country: south_africa, currency: usd, is_default: true)

    assert_not relationship.valid?
    assert relationship.errors[:currency].any?
  end

  test "rejects malformed country codes and calling codes" do
    country = Country.new(
      iso_code: "ZAA",
      name: "Invalid",
      phone_calling_code: "27",
      default_currency: Currency.find_by!(code: "ZAR")
    )

    assert_not country.valid?
    assert country.errors[:iso_code].any?
    assert country.errors[:phone_calling_code].any?
  end
end
