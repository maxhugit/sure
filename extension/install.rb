require "fileutils"
Dir.chdir("/rails")
view = "app/views/accounts/show/_statements.html.erb"
source = File.read(view)
pattern = /^      <% coverage\.months\.each do \|month\| %>\n        <div [^\n]*account_statement_coverage_classes\(month.status\)[^\n]*\n          <p [^\n]*account_statement_coverage_label\(month\)[^\n]*\n          <p [^\n]*account_statements\.coverage\.status[^\n]*\n        <\/div>\n      <% end %>/
abort "Unsupported Sure statements grid" unless source.scan(pattern).one?
abort "Unexpected coverage model" unless File.read("app/models/account_statement/coverage.rb").include?("def missing?")
source.sub!(pattern, <<~'GRID'.chomp)
  <% coverage.months.each do |month| %>
    <%= render "accounts/show/paperless_month", month: month, links: calendar.links(month.date) %>
  <% end %>
GRID
source.sub!(/^<%# locals: .*?%>/) { |line| line + "\n<% calendar = PaperlessCalendar.for(account, Current.user) %>" } or abort "Missing locals"
source.sub!('t("account_statements.account_tab.coverage_description")',
  'calendar.available? ? t("paperless_calendar.description") : t("account_statements.account_tab.coverage_description")') or abort "Missing description"
File.write(view, source)
{ "paperless_calendar.rb" => "app/models/paperless_calendar.rb",
  "month.html.erb" => "app/views/accounts/show/_paperless_month.html.erb",
  "translations.yml" => "config/locales/paperless_calendar.yml" }.each do |src, target|
  abort "Unexpected upstream file #{target}" if File.exist?(target)
  FileUtils.cp(File.join(__dir__, src), target)
end

require_relative "cashflow"
