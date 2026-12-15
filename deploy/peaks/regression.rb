# bin/rails runner - < deploy/peaks/regression.rb
# Uses synthetic balances only. No account or database writes required.
chart = UI::Account::Chart.allocate
def sample(chart, amounts, interval)
  first = Date.new(2024, 2, 1)
  values = amounts.each_with_index.map do |amount, index|
    Series::Value.new(date: first + index, value: Money.new(amount, "EUR"))
  end
  series = Series.new(start_date: first, end_date: first + amounts.size - 1, interval: "1 day", values: values)
  result = chart.send(:bank_chart_series, series, interval)
  raise unless result.start_date == series.start_date && result.end_date == series.end_date
  result.values.map { |point| (point.date - first).to_i }
end
raise unless sample(chart, [ 5, 5, 30, 30, 5, 5 ], "1 month") == [ 0, 1, 2, 3, 4, 5 ]
raise unless sample(chart, [ 3, 15, 5, 7, 8, 6, 3, -12, 10, 4 ], "1 month") == [ 0, 1, 7, 9 ]
raise unless sample(chart, [ 3, -15, 5, 7, 8, 6, 3, 12, 10, 4 ], "1 month") == [ 0, 1, 7, 9 ]
raise unless sample(chart, [ 1 ] * 30, "1 month") == [ 0, 28, 29 ]
raise unless sample(chart, [ 1 ] * 5, "1 week") == [ 0, 3, 4 ]
raise unless sample(chart, [], "1 month").empty?
puts "Chart extrema verified"
