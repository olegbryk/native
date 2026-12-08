class MovieLemmaOccurrencesFinder
  def initialize(movie:, lemma_id:)
    @movie = movie
    @lemma_id = lemma_id
  end

  def call
    rows = lemma_rows
    forms = rows.map { |row| row.word.text }.uniq
    result = SubtitleExamplesFinder.new(@movie.subtitles).call(forms)

    { word: rows.first.lemma.text, terms: forms, examples: examples_for(forms, result) }
  end

  private

  def lemma_rows
    rows = @movie.movie_lemma_words.includes(:lemma, :word).where(lemma_id: @lemma_id).to_a
    raise ActiveRecord::RecordNotFound if rows.empty?

    rows
  end

  def examples_for(forms, result)
    examples = forms.filter_map { |form| result.examples_by_term[form] }.uniq
    result.matching_examples.each do |example|
      break if examples.length >= 3

      examples << example unless examples.include?(example)
    end
    examples
  end
end
