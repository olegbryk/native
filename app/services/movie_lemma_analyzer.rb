require "cgi"
require "digest"
require "engtagger"
require "lemmatizer"

class MovieLemmaAnalyzer
  TIMESTAMP = /\A\d{2}:\d{2}:\d{2}[,.]\d{3}\s+-->\s+\d{2}:\d{2}:\d{2}[,.]\d{3}/
  WORD = SubtitleWordParser::WORD
  POS_MAP = {
    "NN" => :noun, "NNS" => :noun, "NNP" => :noun, "NNPS" => :noun,
    "VB" => :verb, "VBD" => :verb, "VBG" => :verb, "VBN" => :verb,
    "VBP" => :verb, "VBZ" => :verb,
    "JJ" => :adj, "JJR" => :adj, "JJS" => :adj,
    "RB" => :adv, "RBR" => :adv, "RBS" => :adv
  }.freeze

  def initialize(movie, tagger: EngTagger.new(tagset: :ptb), lemmatizer: Lemmatizer.new)
    @movie = movie
    @tagger = tagger
    @lemmatizer = lemmatizer
  end

  def call
    cues = subtitle_cues
    source_words = cues.flat_map { |cue| cue.scan(WORD).map { |word| normalize(word) } }
    tagged_words = @tagger.tag_pairs(cues.join("\n"))
    counts = Hash.new(0)
    skipped = 0
    cursor = 0

    source_words.each do |source_word|
      pairs, cursor = consume_tagged_word(tagged_words, cursor, source_word)
      if pairs.empty?
        skipped += 1
        next
      end

      tag = pairs.filter_map { |_token, pos| POS_MAP[pos.to_s] }.first
      part_of_speech = tag ? tag_name(tag) : "other"
      lemma_text = tag ? normalize(@lemmatizer.lemma(source_word, tag)) : source_word
      lemma_text = source_word if lemma_text.blank?
      counts[[ source_word, lemma_text, part_of_speech ]] += 1
    end

    persist_counts(counts)
    @movie.update_column(:lemma_analysis_digest, Digest::SHA256.hexdigest(@movie.subtitles.to_s))
    { lemma_count: counts.keys.map { |key| key[1] }.uniq.count, analyzed_occurrences: counts.values.sum, skipped_occurrences: skipped }
  end

  private

  def subtitle_cues
    lines = @movie.subtitles.to_s.split(/\r?\n/).reject do |line|
      line.strip.match?(/\A\d+\z/) || line.strip.match?(TIMESTAMP)
    end

    text = CGI.unescapeHTML(lines.join(" ").gsub(/<[^>]*>|\{\\[^}]*\}/, " ")).squish
    text.present? ? [ text ] : []
  end

  def consume_tagged_word(tagged_words, cursor, source_word)
    target = letters(source_word)
    collected = []
    combined = +""

    while cursor < tagged_words.length && combined.length < target.length
      token, pos = tagged_words[cursor]
      cursor += 1
      token_letters = letters(token.to_s)
      next if token_letters.empty?

      collected << [ token, pos ]
      combined << token_letters
    end

    return [ [], cursor ] unless combined == target

    [ collected, cursor ]
  end

  def persist_counts(counts)
    return if counts.empty?

    word_texts = counts.keys.map(&:first).uniq
    word_ids = Word.where(text: word_texts).pluck(:text, :id).to_h
    mapped_counts = counts.filter_map do |(word_text, lemma_text, part_of_speech), frequency|
      word_id = word_ids[word_text]
      next unless word_id

      [ word_id, lemma_text, part_of_speech, frequency ]
    end
    return if mapped_counts.empty?

    lemma_texts = mapped_counts.map { |row| row[1] }.uniq
    Lemma.insert_all(lemma_texts.map { |text| { text: text, created_at: Time.current, updated_at: Time.current } }, unique_by: :index_lemmas_on_text)
    lemma_ids = Lemma.where(text: lemma_texts).pluck(:text, :id).to_h
    timestamp = Time.current
    word_lemma_rows = mapped_counts.map do |word_id, lemma_text, part_of_speech, _frequency|
      { word_id: word_id, lemma_id: lemma_ids.fetch(lemma_text), part_of_speech: part_of_speech, created_at: timestamp, updated_at: timestamp }
    end.uniq { |row| [ row[:word_id], row[:lemma_id], row[:part_of_speech] ] }

    MovieLemmaWord.transaction do
      MovieLemmaWord.where(movie_id: @movie.id).delete_all
      WordLemma.insert_all(word_lemma_rows, unique_by: "index_word_lemmas_on_word_id_and_lemma_id_and_part_of_speech")
      MovieLemmaWord.insert_all!(mapped_counts.map do |word_id, lemma_text, _part_of_speech, frequency|
        { movie_id: @movie.id, word_id: word_id, lemma_id: lemma_ids.fetch(lemma_text), frequency: frequency, created_at: timestamp, updated_at: timestamp }
      end.group_by { |row| [ row[:movie_id], row[:word_id], row[:lemma_id] ] }.map do |_key, rows|
        rows.first.merge(frequency: rows.sum { |row| row[:frequency] })
      end)
    end
  end

  def normalize(text)
    text.to_s.downcase.tr("’", "'")
  end

  def letters(text)
    normalize(text).scan(/\p{L}/).join
  end

  def tag_name(tag)
    { noun: "noun", verb: "verb", adj: "adjective", adv: "adverb" }.fetch(tag)
  end
end
