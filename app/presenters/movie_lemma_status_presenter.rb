class MovieLemmaStatusPresenter
  def initialize(movie:, user:)
    @movie = movie
    @user = user
  end

  def counts
    total = lemma_ids.count
    status_counts = @user.user_lemmas.where(lemma_id: lemma_ids).group(:status).count
    counts = VocabularyStatus::ALL.index_with { |status| status_counts.fetch(status, 0) }
    counts[VocabularyStatus::DEFAULT] = total - VocabularyStatus::ASSIGNABLE.sum { |status| counts.fetch(status) }
    counts
  end

  private

  def lemma_ids
    @movie.movie_lemma_words.select(:lemma_id).distinct
  end
end
