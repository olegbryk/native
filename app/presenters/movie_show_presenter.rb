require "digest"

class MovieShowPresenter
  attr_reader :movie, :word_counts, :lemma_counts, :lemma_count, :lemma_reduction_count

  def initialize(movie, user_id:)
    @movie = movie
    @user_id = user_id
    load_word_counts
    load_lemma_summary
  end

  def lemma_analysis_current?
    @lemma_analysis_current
  end

  def lemma_reduction_percent
    return 0 if word_counts[:total].zero?

    (lemma_reduction_count * 100.0 / word_counts[:total]).round(1)
  end

  private

  def load_word_counts
    @word_counts = { total: movie.movie_words.count }
    VocabularyStatus::ASSIGNABLE.each { |status| @word_counts[status.to_sym] = 0 }
    statuses = UserWord.where(user_id: @user_id, word_id: movie.movie_words.select(:word_id)).group(:status).count
    VocabularyStatus::ASSIGNABLE.each { |status| @word_counts[status.to_sym] = statuses.fetch(status, 0) }
    @word_counts[VocabularyStatus::DEFAULT.to_sym] = @word_counts[:total] - VocabularyStatus::ASSIGNABLE.sum { |status| @word_counts[status.to_sym] }
  end

  def load_lemma_summary
    @lemma_analysis_current = movie.lemma_analysis_digest == Digest::SHA256.hexdigest(movie.subtitles.to_s)
    @lemma_count = @lemma_analysis_current ? movie.movie_lemma_words.distinct.count(:lemma_id) : 0
    lemma_ids = movie.movie_lemma_words.distinct.select(:lemma_id)
    statuses = if @lemma_analysis_current
      UserLemma.where(user_id: @user_id, lemma_id: lemma_ids).group(:status).count
    else
      {}
    end
    @lemma_counts = VocabularyStatus::ASSIGNABLE.to_h { |status| [ status, statuses.fetch(status, 0) ] }
    @lemma_counts[VocabularyStatus::DEFAULT] = @lemma_count - VocabularyStatus::ASSIGNABLE.sum { |status| @lemma_counts.fetch(status) }
    @lemma_reduction_count = [ word_counts[:total] - lemma_count, 0 ].max
  end
end
