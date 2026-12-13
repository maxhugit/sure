month = AccountStatement::Coverage::Month.new(date: Date.new(2024, 1), status: "missing", statements: [], ambiguous_statements: [])
link = PaperlessCalendar::Link.new(url: "https://example.test/documents/1/details", kind: "statement", period: "January")
%w[fr en].each do |locale|
  I18n.with_locale(locale) do
    render = ->(links) { ApplicationController.render(partial: "accounts/show/paperless_month", locals: { month: month, links: links }) }
    raise "bad link" unless render.call([ link ]).include?(link.url)
    raise "wrong fallback" if render.call([]).include?(link.url)
    raise "missing translations" unless I18n.exists?("paperless_calendar.description")
    month.status = "mismatched"
    raise "hidden warning" unless render.call([ link ]).include?(I18n.t("account_statements.coverage.status.mismatched"))
    month.status = "missing"
  end
end
puts "Calendar rendering OK"
