# Run inside the patched image with bin/rails runner.
def schedule(months)
  Loan::AmortizationSchedule.new(principal: 120000, annual_rate: 4, term_months: 120,
    start_date: Date.new(2020, 1, 31), currency: "EUR", period_months: months)
end

[1, 3].each do |months|
  table = schedule(months)
  rows = table.payments
  raise unless rows.size == 120 / months
  raise unless rows.first.interest.amount == 400 * months
  raise unless rows.last.ending_balance.amount.zero?
  raise unless rows.sum { |r| r.principal.amount } == 120000
  raise unless rows.last.date == Date.new(2030, 1, 31)
  rows.each_with_index do |row, i|
    raise unless row.date == (table.start_date >> ((i + 1) * months))
    raise unless row.payment.amount == row.principal.amount + row.interest.amount
  end
  insurance = Loan::Insurance.new(schedule: table, annual_rate: 0.6,
    rate_type: "level_term", principal: Money.new(120000, "EUR"), currency: "EUR")
  raise unless insurance.premiums.first.amount.amount == months * 60
  raise unless insurance.total.amount == 7200
end
puts "PASS monthly and quarterly"
