require "cgi"

class SubtitleExamplesFinder
  Result = Struct.new(:examples_by_term, :matching_examples, keyword_init: true)

  def initialize(subtitles)
    @subtitles = subtitles.to_s
  end

  def call(terms, limit: nil)
    patterns = patterns_for(terms)
    examples_by_term = {}
    matching_examples = []

    subtitle_blocks.each do |lines|
      example = example_for(lines)
      next unless example

      matched_terms = patterns.select { |_term, pattern| example[:text].match?(pattern) }.keys
      next if matched_terms.empty?

      matching_examples << example
      matched_terms.each { |term| examples_by_term[term] ||= example }
      break if limit && matching_examples.length >= limit
    end

    Result.new(examples_by_term: examples_by_term, matching_examples: matching_examples)
  end

  private

  def patterns_for(terms)
    terms.index_with do |term|
      Regexp.new("(?<![\\p{L}])#{Regexp.escape(term)}(?![\\p{L}])", Regexp::IGNORECASE)
    end
  end

  def subtitle_blocks
    @subtitles.split(/\r?\n\s*\r?\n/).map { |block| block.lines.map(&:strip).reject(&:empty?) }
  end

  def example_for(lines)
    timestamp_index = lines.index { |line| line.include?("-->") }
    return unless timestamp_index

    text = CGI.unescapeHTML(lines.drop(timestamp_index + 1).join(" ").gsub(/<[^>]*>/, " "))
    { time: lines[timestamp_index], text: text }
  end
end
