require "minitest/autorun"
require_relative "paperless_calendar"
require "ostruct"

class CalendarTest < Minitest::Test
  def row(id, first = "2024-01-03", last = "2024-02-02", kind = "statement")
    { "from" => first, "to" => last, "document" => id, "kind" => kind }
  end

  def calendar(*rows, origin: "https://example.test")
    PaperlessCalendar.new({ "origin" => origin, "accounts" => { "one" => rows, "two" => [ row(99) ] } }, "one")
  end

  def test_shifted_period
    index = calendar(row(1))
    assert_equal [ "https://example.test/documents/1/details" ], index.links(Date.new(2024, 1)).map(&:url)
    assert_empty index.links(Date.new(2024, 2))
  end

  def test_short_opening_month
    index = calendar(row(1, "2024-04-22", "2024-07-01").merge("opening_month" => "2024-04"))
    assert_equal 1, index.links(Date.new(2024, 4)).size
    assert_empty index.links(Date.new(2024, 7))
  end

  def test_priority
    index = calendar(row(7, "2024-01-01", "2024-12-13", "export"), row(2), row(2))
    assert_equal [ "statement" ], index.links(Date.new(2024, 1)).map(&:kind)
    assert_equal [ "export" ], index.links(Date.new(2024, 12)).map(&:kind)
    assert_empty index.links(Date.new(2025, 1))
  end

  def test_distinct_documents_and_invalid_data
    assert_equal 2, calendar(row(2), row(3)).links(Date.new(2024, 1)).size
    refute calendar(row("../"), row(0), row(2, "bad")).available?
    refute calendar(row(2), origin: "http://example.test").available?
    refute calendar(row(2), origin: "https://example.test@other.test").available?
  end

  def test_access
    account = OpenStruct.new(id: 1, family_id: 1, owner_id: 10)
    File.stub(:file?, ->(*) { flunk "read for unauthorized user" }) do
      refute PaperlessCalendar.for(account, nil).available?
      refute PaperlessCalendar.for(account, OpenStruct.new(id: 10, family_id: 2)).available?
      refute PaperlessCalendar.for(account, OpenStruct.new(id: 11, family_id: 1)).available?
    end
  end
end
