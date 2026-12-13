# Production read-only check, rendered as the account owner. No session is persisted.
index = JSON.parse(File.read(PaperlessCalendar::FILE))
raise "Empty index" if index.fetch("accounts").empty?
index.fetch("accounts").each do |uuid, documents|
  account = Account.find(uuid)
  Current.reset
  Current.session = Session.new(user: account.owner)
  calendar = PaperlessCalendar.for(account, Current.user)
  raise "Calendar not available" unless calendar.available?
  year = documents.map { |r| Date.iso8601(r.fetch("to")).year }.max
  coverage = AccountStatement::Coverage.for_year(account, year)
  locals = { account: account, coverage: coverage, statements: [], reconciliation_statuses: {}, can_manage_statements: false }
  html = I18n.with_locale(:fr) { ApplicationController.render(partial: "accounts/show/statements", locals: locals) }
  expected = coverage.months.flat_map { |m| calendar.links(m.date) }
  raise "No links" if expected.empty?
  raise "Missing link" unless expected.all? { |link| html.include?(link.url) }
  raise "Incorrect link count" unless html.scan(%r{/documents/\d+/details}).length == expected.length
  raise "Translations" if html.include?("translation_missing")
  puts "Statement calendar verified (#{year}, #{expected.size} links)"
end
