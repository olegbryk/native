require "cgi"

class SubtitleWordParser
  TIMESTAMP = /\A\d{2}:\d{2}:\d{2}[,.]\d{3}\s+-->\s+\d{2}:\d{2}:\d{2}[,.]\d{3}/
  WORD = /\p{L}+(?:['’]\p{L}+)*/

  def self.call(subtitles)
    return {} if subtitles.blank?

    lines = subtitles.split(/\r?\n/).reject do |line|
      line.strip.match?(/\A\d+\z/) || line.strip.match?(TIMESTAMP)
    end
    text = CGI.unescapeHTML(lines.join(" ").gsub(/<[^>]*>|\{\\[^}]*\}/, " "))
    text.scan(WORD).map { |word| word.downcase.tr("’", "'") }.tally
  end
end
