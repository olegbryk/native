class MovieLemmaStatusUpdater
  def initialize(movie:, user:, lemma_id:, status:)
    @movie = movie
    @user = user
    @lemma_id = lemma_id
    @status = status
  end

  def call
    ensure_lemma_belongs_to_movie!
    UserLemmaStatusSync.update_lemma!(user_id: @user.id, lemma_id: @lemma_id, status: @status)
    UserMovieActivity.record!(user_id: @user.id, movie_id: @movie.id)
  end

  private

  def ensure_lemma_belongs_to_movie!
    exists = @movie.movie_lemma_words.where(lemma_id: @lemma_id).exists?
    raise ActiveRecord::RecordNotFound unless exists
  end
end
