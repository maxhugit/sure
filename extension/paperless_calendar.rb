require "json"
require "uri"
require "date"

# Local metadata only. Authorization to view a statement stays with Paperless.
class PaperlessCalendar
  Link = Struct.new(:url, :kind, :period, keyword_init: true)
  FILE = "/run/sure-paperless/index.json"

  def self.for(account, user)
    return new unless user && account.owner_id == user.id && user.family_id == account.family_id
    return new unless File.file?(FILE)

    new(JSON.parse(File.read(FILE)), account.id.to_s)
  rescue SystemCallError, JSON::ParserError
    Rails.logger.warn("Cannot read the Paperless calendar index")
    new
  end

  def initialize(config = {}, key = nil)
    @months = {}
    return unless config.is_a?(Hash) && config["accounts"].is_a?(Hash)
    origin = config["origin"]
    return unless origin.is_a?(String) && origin.match?(%r{\Ahttps://[a-z0-9.-]+(:[0-9]+)?\z}i)
    rows = config["accounts"][key]
    return unless rows.is_a?(Array)

    rows.each do |item|
      next unless item.is_a?(Hash) && item["document"].is_a?(Integer) && item["document"].positive?
      next unless %w[statement export].include?(item["kind"])
      first = Date.iso8601(item["from"].to_s)
      last = Date.iso8601(item["to"].to_s)
      next unless (0..3660).cover?((last - first).to_i)
      link = Link.new(url: "#{origin}/documents/#{item["document"]}/details", kind: item["kind"],
        period: "#{first.strftime('%d/%m/%Y')} – #{last.strftime('%d/%m/%Y')}")
      month = Date.new(first.year, first.month, 1)
      while month <= last
        finish = month.next_month - 1
        days = [ last, finish ].min - [ first, month ].max + 1
        if days * 2 > finish.day || item["kind"] == "export" || item["opening_month"] == month.strftime("%Y-%m")
          (@months[month] ||= []) << link
        end
        month = month.next_month
      end
    rescue Date::Error
      next
    end
  end

  def links(date)
    options = @months.fetch(date, []).uniq(&:url)
    statements = options.select { |link| link.kind == "statement" }
    statements.empty? ? options : statements
  end

  def available?
    @months.any?
  end
end
