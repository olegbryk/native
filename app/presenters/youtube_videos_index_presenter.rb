class YoutubeVideosIndexPresenter
  Item = Struct.new(:video, :word_counts, :last_studied_at, :has_vocabulary, keyword_init: true)
  SORTS = %w[recent recent_studied unknown_count].freeze
  PER_PAGE = 50

  attr_reader :items, :sort, :query, :pagination

  def initialize(videos:, params: {}, user_id:)
    @user_id = user_id
    @sort = params[:sort].presence_in(SORTS) || "recent"
    @query = params[:query].to_s.strip
    @items = build_items(videos)
    filter_items!
    sort_items!
    @pagination = ListPagination.new(page: params[:page], total_count: @items.length, per_page: PER_PAGE)
    @items = @items.slice(@pagination.offset, PER_PAGE) || []
  end

  private

  def build_items(videos)
    movies = videos.filter_map(&:analysis_movie)
    movie_ids = movies.map(&:id)
    word_totals = MovieWord.where(movie_id: movie_ids).group(:movie_id).count
    unless @user_id
      return videos.map do |video|
        movie = video.analysis_movie
        Item.new(
          video: video,
          word_counts: nil,
          last_studied_at: nil,
          has_vocabulary: movie && word_totals.fetch(movie.id, 0).positive?
        )
      end
    end

    activity_dates = UserMovieActivity.where(user_id: @user_id, movie_id: movie_ids).pluck(:movie_id, :last_studied_at).to_h
    word_statuses = UserWord.joins(word: :movie_words)
      .where(user_id: @user_id, movie_words: { movie_id: movie_ids })
      .group("movie_words.movie_id", :status).count

    videos.map do |video|
      movie = video.analysis_movie
      next Item.new(video: video, word_counts: empty_counts, last_studied_at: nil, has_vocabulary: false) unless movie

      word_counts = status_counts(word_statuses, movie.id, word_totals.fetch(movie.id, 0))

      Item.new(
        video: video,
        word_counts: word_counts,
        last_studied_at: activity_dates[movie.id],
        has_vocabulary: word_totals.fetch(movie.id, 0).positive?
      )
    end
  end

  def status_counts(statuses, movie_id, total)
    counts = VocabularyStatus::ASSIGNABLE.index_with { |status| statuses.fetch([ movie_id, status ], 0) }
    counts[VocabularyStatus::DEFAULT] = total - counts.values.sum
    counts
  end

  def empty_counts
    VocabularyStatus::ALL.index_with(0)
  end

  def filter_items!
    @items.select! { |item| item.last_studied_at.present? } if sort == "recent_studied"
    return if query.blank?

    @items.select! { |item| item.video.title.downcase.include?(query.downcase) }
  end

  def sort_items!
    @items.sort_by! do |item|
      recent = -item.video.created_at.to_f

      next recent unless @user_id

      words_total = item.word_counts.values.sum
      case sort
      when "unknown_count"
        [ words_total.zero? ? 1 : 0, words_total - item.word_counts.fetch("known"), recent ]
      when "recent_studied"
        [ -item.last_studied_at.to_f, recent ]
      else
        [ recent ]
      end
    end
  end
end
