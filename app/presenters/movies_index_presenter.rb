require "digest"

class MoviesIndexPresenter
  Item = Struct.new(:entry, :word_counts, :lemma_counts, :lemma_analyzed, :unknown_word_count, :unknown_word_ratio, :last_studied_at, keyword_init: true) do
    delegate :movie, :priority, :position, to: :entry
  end

  STATUSES = %w[known unknown learning].freeze
  SORTS = %w[recent recent_studied unknown_count unknown_percentage].freeze
  PER_PAGE = 50

  attr_reader :items, :sort, :pagination

  def initialize(params:, user_id:)
    @user_id = user_id
    @sort = params[:sort].presence_in(SORTS)
    entries = MovieQueueEntry.includes(:movie).order(priority: :desc, position: :asc).to_a

    @items = build_items(entries)
    sort_items!
    @pagination = ListPagination.new(page: params[:page], total_count: @items.length, per_page: PER_PAGE)
    @items = @items.slice(@pagination.offset, PER_PAGE) || []
  end

  private

  def build_items(entries)
    movie_ids = entries.map(&:movie_id)
    activity_dates = UserMovieActivity.where(user_id: @user_id, movie_id: movie_ids).pluck(:movie_id, :last_studied_at).to_h
    word_totals = MovieWord.where(movie_id: movie_ids).group(:movie_id).count
    word_statuses = UserWord.joins(word: :movie_words)
      .where(user_id: @user_id, movie_words: { movie_id: movie_ids })
      .group("movie_words.movie_id", :status).count

    analyzed_movie_ids = entries.filter_map do |entry|
      movie = entry.movie
      movie.id if movie.lemma_analysis_digest == Digest::SHA256.hexdigest(movie.subtitles.to_s)
    end
    lemma_totals = MovieLemmaWord.where(movie_id: analyzed_movie_ids).group(:movie_id).distinct.count(:lemma_id)
    lemma_statuses = UserLemma.joins("INNER JOIN movie_lemma_words ON movie_lemma_words.lemma_id = user_lemmas.lemma_id")
      .where(user_id: @user_id, movie_lemma_words: { movie_id: analyzed_movie_ids })
      .group("movie_lemma_words.movie_id", :status).distinct.count("user_lemmas.lemma_id")

    entries.map do |entry|
      movie_id = entry.movie_id
      total_words = word_totals.fetch(movie_id, 0)
      counts = status_counts(word_statuses, movie_id, total_words)
      total_lemmas = lemma_totals.fetch(movie_id, 0)
      lemma_counts = status_counts(lemma_statuses, movie_id, total_lemmas)
      analyzed = analyzed_movie_ids.include?(movie_id)

      Item.new(
        entry: entry,
        word_counts: counts,
        lemma_counts: lemma_counts,
        lemma_analyzed: analyzed,
        unknown_word_count: counts.fetch("unseen"),
        unknown_word_ratio: total_words.zero? ? nil : counts.fetch("unseen").to_f / total_words,
        last_studied_at: activity_dates[movie_id]
      )
    end
  end

  def status_counts(statuses, movie_id, total)
    counts = STATUSES.index_with { |status| statuses.fetch([ movie_id, status ], 0) }
    counts["unseen"] = total - counts.values.sum
    counts
  end

  def sort_items!
    @items.select! { |item| item.last_studied_at.present? } if sort == "recent_studied"

    @items.sort_by! do |item|
      tie_breakers = [ item.priority * -1, item.position ]
      case sort
      when "recent"
        [ -item.movie.created_at.to_f, item.movie.id ]
      when "recent_studied"
        [ -item.last_studied_at.to_f, -item.movie.created_at.to_f ]
      when "unknown_count"
        [ item.word_counts.values.sum.zero? ? 1 : 0, item.unknown_word_count, *tie_breakers ]
      when "unknown_percentage"
        [ item.unknown_word_ratio.nil? ? 1 : 0, item.unknown_word_ratio || 0, *tie_breakers ]
      else
        tie_breakers
      end
    end
  end
end
