class MovieVocabularyPresenter
  attr_reader :movie, :status_filter, :word_counts, :words, :statuses

  def initialize(movie, requested_status:, user_id:)
    @movie = movie
    @user_id = user_id
    @status_filter = VocabularyStatus::ALL.include?(requested_status) ? requested_status : VocabularyStatus::DEFAULT
    load_word_counts
    load_words
    @words = @words.to_a
    @statuses = UserWord.where(user_id: @user_id, word_id: @words.map(&:word_id)).pluck(:word_id, :status).to_h
  end

  private

  def load_word_counts
    @word_counts = VocabularyStatus::ALL.index_with(0)
    @word_counts[VocabularyStatus::DEFAULT] = movie.movie_words.count
    UserWord.where(user_id: @user_id, word_id: movie.movie_words.select(:word_id)).group(:status).count
      .each { |status, count| @word_counts[status] = count }
    @word_counts[VocabularyStatus::DEFAULT] -= VocabularyStatus::ASSIGNABLE.sum { |status| @word_counts.fetch(status) }
  end

  def load_words
    @words = movie.movie_words.includes(:word)
      .joins(:word)
      .joins("LEFT JOIN user_words ON user_words.word_id = movie_words.word_id AND user_words.user_id = #{@user_id.to_i}")
      .order(Arel.sql("CASE WHEN user_words.id IS NULL THEN 0 ELSE 1 END ASC"), frequency: :desc, word_id: :asc)

    @words = if status_filter == VocabularyStatus::DEFAULT
      @words.where("user_words.id IS NULL")
    else
      @words.where(user_words: { status: status_filter })
    end
  end
end
