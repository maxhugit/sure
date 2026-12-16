# Execute with bin/rails runner after migrating. No persisted fixtures.
ActiveRecord::Base.transaction do
  ActiveRecord::Base.connection.execute("SET TRANSACTION READ ONLY")
  start = Date.new(2025, 1, 1)
  data = { start => 10, start + 2 => 500, start + 21 => 100, start + 35 => 30, start + 40 => 60 }
  fake = Object.new
  fake.define_singleton_method(:monthly_income_expense_totals) do |period:|
    data.select { |day, _| period.date_range.cover?(day) }.group_by { |day, _| day.beginning_of_month }
      .transform_values { |rows| { income: rows.sum(&:last), expense: 0 } }
  end
  fake.define_singleton_method(:totals_for) do |period, tag_ids:|
    raise unless tag_ids == [7]
    n = data.sum { |day, v| period.date_range.cover?(day) ? v : 0 }
    Struct.new(:income_money, :expense_money).new(Money.new(n, "EUR"), Money.new(0, "EUR"))
  end
  [[], [Struct.new(:id).new(7)]].each do |tags|
    [[14, 30, 100], [21, 21, 100], [0, 30, 610], [14, 36, 130], [43, 48, 0]].each do |first, last, expected|
      c = ReportsController.new
      c.instance_variable_set(:@filter_tags, tags)
      c.instance_variable_set(:@start_date, start + first)
      c.instance_variable_set(:@end_date, start + last)
      rows = c.send(:build_trends_data, income_statement: fake)
      raise unless rows.sum { |row| row[:net] } == expected
    end
  end
  puts "PASS partial periods with and without tags"

  f = Family.new
  root_id, child_id, unrelated_id = Array.new(3) { SecureRandom.uuid }
  root = Struct.new(:id,:name).new(root_id, "Savings")
  categories = Object.new
  categories.define_singleton_method(:find_by) { |**args| root if args == {id: root_id, parent_id: nil} }
  categories.define_singleton_method(:where) { |**args| args == {parent_id: root_id} ? [{id: child_id}] : [] }
  f.define_singleton_method(:categories) { categories }
  [nil, unrelated_id, root_id].each do |selected|
    f.investment_root_id = selected
    [false,true].each do |spending|
      f.investment_contributions_as_spending = spending
      ["Savings", "Placements", "A"].each do |name|
        root.name = name
        role = f.reporting_role_sql("tx", "tx")
        q = "SELECT #{role} FROM (VALUES (1,'standard',10,'#{child_id}'), (2,'loan_payment',10,'#{root_id}'),
          (3,'investment_contribution',10,NULL), (4,'standard',-10,'#{child_id}'), (5,'standard',2,'#{unrelated_id}'),
          (6,'loan_payment',-10,NULL)) tx(position,kind,amount,category_id) ORDER BY position"
        capital = selected == root_id && !spending ? "investment" : "expense"
        expected = [capital, capital, spending ? "expense" : "investment", "income", "expense", "expense"]
        raise unless ActiveRecord::Base.connection.select_values(q) == expected
      end
    end
  end
  puts "PASS reporting roles, scope, renaming and preferences"
end
