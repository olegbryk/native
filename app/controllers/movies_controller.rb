class MoviesController < ApplicationController
  rescue_from RandomMovies::ApiError, with: :api_unavailable
  rescue_from SubdlSubtitles::ApiError, with: :api_unavailable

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
    latest_priority = MovieQueueEntry.maximum(:priority)
    current_priority_count = latest_priority ? MovieQueueEntry.where(priority: latest_priority).count : 0
    if current_priority_count >= 10
      latest_priority = latest_priority.to_i + 1
      current_priority_count = 0
    end
    needed_count = 10 - current_priority_count
    movies = needed_count.positive? ? movies_with_subtitles(count: needed_count) : []

    if movies.empty?
      Movie.update_all(is_new: false)
      redirect_to root_path, alert: @reroll_error || "Нових фільмів не знайдено."
      return
    end

    Movie.transaction do
      Movie.where(is_new: true).update_all(is_new: false)
      priority = latest_priority || 1
      starting_position = current_priority_count

      movies.each_with_index do |movie_data, index|
        movie = Movie.find_or_initialize_by(imdb_id: movie_data.fetch(:imdb_id))
        movie.assign_attributes(movie_data.slice(:title, :year, :imdb_rating, :subtitles))
        movie.is_new = true
        movie.save!
        MovieQueueEntry.create!(movie: movie, priority: priority, position: starting_position + index)
      end
    end

    redirect_to root_path
  end

  private

  def movies_with_subtitles(count:)
    selected = []
    seen_ids = MovieQueueEntry.joins(:movie).pluck("movies.imdb_id").to_set

    10.times do
      break if selected.size >= count

      candidates = RandomMovies.fetch(count: 10)
      candidates.each do |data|
        imdb_id = data.fetch(:imdb_id)
        next unless seen_ids.add?(imdb_id)

        existing_movie = Movie.find_by(imdb_id: imdb_id)
        subtitles = existing_movie&.subtitles.presence || SubdlSubtitles.fetch(imdb_id)
        next if subtitles.blank?

        selected << data.merge(subtitles: subtitles)
        break if selected.size >= count
      end
    end

    selected
  rescue RandomMovies::ApiError, SubdlSubtitles::ApiError => error
    Rails.logger.warn("Random movie lookup stopped after finding #{selected.size} films: #{error.message}")
    @reroll_error = if error.message.match?(/api_download_limit_exceeded|HTTP 429/i)
      "Не вдалося завантажити субтитри: SubDL вичерпав безкоштовний денний ліміт у 50 завантажень. Спробуйте пізніше."
    else
      "Нових фільмів не знайдено: #{error.message}"
    end
    selected
  end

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
