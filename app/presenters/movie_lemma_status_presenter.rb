class MovieLemmaStatusPresenter
  STATUSES = UserLemmaStatusSync::STATUSES
  TRACKED_STATUSES = %w[known unknown learning].freeze

  def initialize(movie:, user:)
    @movie = movie
    @user = user
  end

  def counts
    total = lemma_ids.count
    status_counts = @user.user_lemmas.where(lemma_id: lemma_ids).group(:status).count
    counts = STATUSES.index_with { |status| status_counts.fetch(status, 0) }
    counts["unseen"] = total - TRACKED_STATUSES.sum { |status| counts.fetch(status) }
    counts
  end

  private

  def lemma_ids
    @movie.movie_lemma_words.select(:lemma_id).distinct
  end
end
