class MoviesController < ApplicationController
  rescue_from RandomMovies::ApiError, with: :api_unavailable

  def index
    priorities = MovieQueueEntry.distinct.order(priority: :desc).pluck(:priority)
    latest_priority = priorities.first
    requested_priority = params[:priority].presence&.to_i
    priority = requested_priority && priorities.include?(requested_priority) ? requested_priority : latest_priority
    @current_priority = priority
    @previous_priority = priorities.find { |candidate| candidate < priority } if priority
    @next_priority = priorities.find { |candidate| candidate > priority } if priority
    @queue_entries = if priority
      MovieQueueEntry.includes(:movie).where(priority: priority).order(:position)
    else
      []
    end
    movie_ids = @queue_entries.map(&:movie_id)
    @movie_word_totals = MovieWord.where(movie_id: movie_ids).group(:movie_id).count
    @movie_word_status_counts = UserWord.joins(word: :movie_words)
      .where(user_id: 1, movie_words: { movie_id: movie_ids })
      .group("movie_words.movie_id", :status).count
  end

  def show
    @movie = Movie.find_by!(imdb_id: params[:id])
    unless @movie.subtitles.present?
      subtitles = SubdlSubtitles.fetch(@movie.imdb_id)
      @movie.update!(subtitles: subtitles) if subtitles
    end
    load_word_counts
  rescue SubdlSubtitles::MissingApiKey
    @subtitle_key_missing = true
    load_word_counts
  rescue SubdlSubtitles::ApiError => error
    Rails.logger.warn("Subtitle download failed for movie #{@movie.id}: #{error.message}")
    @subtitle_error = true
    load_word_counts
  end

  def vocabulary
    @movie = Movie.find_by!(imdb_id: params[:id])
    @word_counts = { "unseen" => @movie.movie_words.count, "known" => 0, "unknown" => 0, "learning" => 0 }
    UserWord.where(user_id: 1, word_id: @movie.movie_words.select(:word_id))
      .group(:status).count.each { |status, count| @word_counts[status] = count }
    @word_counts["unseen"] -= @word_counts.values_at("known", "unknown", "learning").sum

    @status_filter = %w[unseen known unknown learning].include?(params[:status]) ? params[:status] : "unseen"
    @words = @movie.movie_words.includes(:word)
      .joins(:word)
      .joins("LEFT JOIN user_words ON user_words.word_id = movie_words.word_id AND user_words.user_id = 1")
      .order(Arel.sql("CASE WHEN user_words.id IS NULL THEN 0 ELSE 1 END ASC"), frequency: :desc, word_id: :asc)
    if @status_filter == "unseen"
      @words = @words.where("user_words.id IS NULL")
    else
      @words = @words.where(user_words: { status: @status_filter })
    end
    @statuses = UserWord.where(user_id: 1, word_id: @movie.movie_words.select(:word_id)).pluck(:word_id, :status).to_h
  end

  def reroll
    movies = RandomMovies.fetch

    Movie.transaction do
      priority = MovieQueueEntry.maximum(:priority).to_i + 1

      movies.each_with_index do |movie_data, position|
        movie = Movie.find_or_initialize_by(imdb_id: movie_data.fetch(:imdb_id))
        movie.assign_attributes(movie_data.slice(:title, :year, :imdb_rating))
        movie.save!
        MovieQueueEntry.create!(movie: movie, priority: priority, position: position)
      end
    end

    redirect_to root_path
  end

  private

  def load_word_counts
    @word_counts = { total: @movie.movie_words.count, known: 0, unknown: 0, learning: 0 }
    statuses = UserWord.where(user_id: 1, word_id: @movie.movie_words.select(:word_id)).group(:status).count
    %w[known unknown learning].each { |status| @word_counts[status.to_sym] = statuses.fetch(status, 0) }
    @word_counts[:unseen] = @word_counts[:total] - @word_counts.values_at(:known, :unknown, :learning).sum
  end

  def api_unavailable
    render :error, status: :service_unavailable
  end
end
