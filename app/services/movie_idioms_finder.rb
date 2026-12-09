# frozen_string_literal: true

require "cgi"

class MovieIdiomsFinder
  Node = Struct.new(:children, :idiom_ids, keyword_init: true)
  Match = Struct.new(:idiom, :frequency, :example, :examples, keyword_init: true)

  DICTIONARY_MUTEX = Mutex.new
  FUNCTION_WORDS = %w[
    a an and am are as at be been being but by can could did do does for from had has have
    he her hers him his i i'm if in is it its me might mine must my of on or our ours she
    should so than that the their theirs them they this those to us was we were what when
    where which who will with would you your yours
  ].freeze
  SHORT_IDIOMS = %w[
    at all as well by far by heart ever since for good in fact in order no longer no way
    of course on purpose on time once more right away so far
  ].freeze

  def initialize(subtitles)
    @subtitles = subtitles.to_s
  end

  def call
    @dictionary = self.class.dictionary
    occurrences = Hash.new { |hash, idiom_id| hash[idiom_id] = { frequency: 0, examples: [] } }
    subtitle_cues.each do |cue|
      words = tokens(cue.fetch(:text))
      words.each_index do |index|
        matched_idiom_ids(words, index).each do |idiom_id|
          occurrence = occurrences[idiom_id]
          occurrence[:frequency] += 1
          occurrence[:examples] << cue if occurrence[:examples].length < 3 && !occurrence[:examples].include?(cue)
        end
      end
    end

    idioms_by_id = occurrences.keys.each_slice(500).flat_map do |idiom_ids|
      Idiom.includes(:idiom_senses).where(id: idiom_ids)
    end.index_by(&:id)
    occurrences.filter_map do |idiom_id, occurrence|
      idiom = idioms_by_id[idiom_id]
      Match.new(
        idiom: idiom,
        frequency: occurrence[:frequency],
        example: occurrence[:examples].first,
        examples: occurrence[:examples]
      ) if idiom
    end.sort_by { |match| [ -match.frequency, match.idiom.phrase.downcase ] }
  end

  private

  def matched_idiom_ids(words, start_index)
    node = @dictionary
    matches = []
    index = start_index
    while index < words.length
      node = node.children[words[index]]
      break unless node

      matches = node.idiom_ids if node.idiom_ids
      index += 1
    end
    matches
  end

  def subtitle_cues
    @subtitles.split(/\r?\n\s*\r?\n/).filter_map do |block|
      lines = block.lines.map(&:strip).reject(&:empty?)
      timestamp_index = lines.index { |line| line.include?("-->") }
      next unless timestamp_index

      text = lines.drop(timestamp_index + 1).join(" ").gsub(/<[^>]*>/, " ")
      text = CGI.unescapeHTML(text)
      next if tokens(text).empty?

      { time: lines[timestamp_index], text: text.squish }
    end
  end

  def tokens(text)
    text.downcase.scan(/[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}\p{N}]+)*/u).map { |token| token.tr("’", "'") }
  end

  class << self
    def dictionary
      idiom_count = Idiom.count
      return @dictionary if @dictionary && @dictionary_count == idiom_count

      DICTIONARY_MUTEX.synchronize do
        next @dictionary if @dictionary && @dictionary_count == idiom_count

        @dictionary = build_dictionary
        @dictionary_count = idiom_count
        @dictionary
      end
    end

    private

    def build_dictionary
      root = Node.new(children: {}, idiom_ids: nil)
      Idiom.find_each do |idiom|
        words = tokens(idiom.phrase)
        next if words.length < 2
        too_generic = words.length == 2 && words.count { |word| !FUNCTION_WORDS.include?(word) } < 2
        next if too_generic && !SHORT_IDIOMS.include?(words.join(" "))

        node = root
        words.each do |word|
          node.children[word] ||= Node.new(children: {}, idiom_ids: nil)
          node = node.children[word]
        end
        (node.idiom_ids ||= []) << idiom.id
      end
      root
    end

    def tokens(text)
      text.downcase.scan(/[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}\p{N}]+)*/u).map { |token| token.tr("’", "'") }
    end
  end
end
