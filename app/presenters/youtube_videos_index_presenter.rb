require "digest"

class YoutubeVideosIndexPresenter
  Item = Struct.new(:video, :word_counts, :lemma_counts, :lemma_analyzed, keyword_init: true)
  STATUSES = %w[known unknown learning].freeze

  attr_reader :items

  def initialize(videos:, user_id: 1)
    @user_id = user_id
    @items = build_items(videos)
  end

  private

  def build_items(videos)
    movies = videos.filter_map(&:analysis_movie)
    movie_ids = movies.map(&:id)
    word_totals = MovieWord.where(movie_id: movie_ids).group(:movie_id).count
    word_statuses = UserWord.joins(word: :movie_words)
      .where(user_id: @user_id, movie_words: { movie_id: movie_ids })
      .group("movie_words.movie_id", :status).count

    analyzed_movie_ids = movies.filter_map do |movie|
      movie.id if movie.lemma_analysis_digest == Digest::SHA256.hexdigest(movie.subtitles.to_s)
    end
    lemma_totals = MovieLemmaWord.where(movie_id: analyzed_movie_ids).group(:movie_id).distinct.count(:lemma_id)
    lemma_statuses = UserLemma.joins("INNER JOIN movie_lemma_words ON movie_lemma_words.lemma_id = user_lemmas.lemma_id")
      .where(user_id: @user_id, movie_lemma_words: { movie_id: analyzed_movie_ids })
      .group("movie_lemma_words.movie_id", :status).distinct.count("user_lemmas.lemma_id")

    videos.map do |video|
      movie = video.analysis_movie
      next Item.new(video: video, word_counts: empty_counts, lemma_counts: empty_counts, lemma_analyzed: false) unless movie

      Item.new(
        video: video,
        word_counts: status_counts(word_statuses, movie.id, word_totals.fetch(movie.id, 0)),
        lemma_counts: status_counts(lemma_statuses, movie.id, lemma_totals.fetch(movie.id, 0)),
        lemma_analyzed: analyzed_movie_ids.include?(movie.id)
      )
    end
  end

  def status_counts(statuses, movie_id, total)
    counts = STATUSES.index_with { |status| statuses.fetch([ movie_id, status ], 0) }
    counts["unseen"] = total - counts.values.sum
    counts
  end

  def empty_counts
    { "known" => 0, "unknown" => 0, "learning" => 0, "unseen" => 0 }
  end
end
