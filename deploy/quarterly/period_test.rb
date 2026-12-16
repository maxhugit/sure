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

options = { principal: 120000, annual_rate: 4, term_months: 120, start_date: Date.new(2024, 1, 31), period_months: 3, currency: 'EUR' }
def table_for(options)
  Loan::AmortizationSchedule.new(**options)
end
%w[EUR USD JPY KWD].each do |currency|
  rows = table_for(options.merge(currency: currency)).payments
  raise unless rows.sum { |row| row.principal.amount } == 120000 && rows.last.ending_balance.amount.zero?
end
begin
  table_for(options.merge(term_months: 121))
  raise "partial quarterly term accepted"
rescue ArgumentError
end
raise unless table_for(options.merge(annual_rate: 0)).total_interest.amount.zero?
raise unless table_for(options.merge(day_count_convention: :actual_365)).payments.first.interest.amount == (120000.to_d * 0.04.to_d * 90 / 365).round(2)
ordinary = table_for(options).payments
level = table_for(options.merge(level_final_installment: true)).payments
raise unless level.last.payment.amount == level.first.payment.amount
raise unless ordinary.last.interest.amount == (ordinary.last.principal.amount * 0.01.to_d).round(2)
raise unless level.first(39) == ordinary.first(39)
resolver = Object.new
def resolver.accrual_rate_for(date)
  date < Date.new(2025, 1, 31) ? 4 : 6
end
def resolver.re_amortisation_events(from, to)
  [{ date: Date.new(2025, 1, 31), rate: 6 }]
end
variable = table_for(options.merge(rate_resolver: resolver))
raise unless variable.re_amortising? && variable.payments.last.ending_balance.amount.zero?
raise unless variable.payments[4].interest.amount == (variable.payments[3].ending_balance.amount * 0.015.to_d).round(2)
projection = Loan::PayoffProjection.new(nil, as_of: options[:start_date], extra: 100)
projection.instance_variable_set(:@schedule, table_for(options))
raise unless projection.send(:extra_for, 0) == 300
raise unless projection.send(:extra_for, 1) == 300
early = Loan::Simulator.new(starting_balance: options[:principal], accrual_start_date: options[:start_date],
  payment_schedule: ordinary.map(&:date), accrual_rate_for: ->(_) { 4 }, period_months: 3,
  currency_precision: 2, payment_strategy: :scheduled, payment_amount: ->(**) { ordinary.first.payment.amount + 300 }).run
raise unless early.payments.size < 40 && early.payments.last[:ending_balance].zero?
puts "PASS variable rates, currency precision, conventions, rounding and extra payments"
