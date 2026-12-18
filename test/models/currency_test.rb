require "test_helper"

class CurrencyTest < ActiveSupport::TestCase
  test "stores an ISO 4217 currency code" do
    currency = Currency.create!(code: "EUR", name: "Euro", symbol: "€", decimal_places: 2)

    assert_equal "EUR", currency.code
    assert_equal 2, currency.decimal_places
  end

  test "rejects malformed currency codes" do
    currency = Currency.new(code: "US", name: "Invalid", symbol: "$")

    assert_not currency.valid?
    assert currency.errors[:code].any?
  end

  test "rejects unsupported decimal precision" do
    currency = Currency.new(code: "ABC", name: "Example", symbol: "A", decimal_places: 5)

    assert_not currency.valid?
    assert currency.errors[:decimal_places].any?
  end
end
