class MoviesController < ApplicationController
  rescue_from RandomMovies::ApiError, with: :api_unavailable
  rescue_from SubdlSubtitles::ApiError, with: :api_unavailable

  def index
    @presenter = MoviesIndexPresenter.new(params: params)
  end

  def show
    @movie = Movie.find_by!(imdb_id: params[:id])
    begin
      unless @movie.subtitles.present?
        subtitles = SubdlSubtitles.fetch(@movie.imdb_id)
        @movie.update!(subtitles: subtitles) if subtitles
      end
    rescue SubdlSubtitles::MissingApiKey
      @subtitle_key_missing = true
    rescue SubdlSubtitles::ApiError => error
      Rails.logger.warn("Subtitle download failed for movie #{@movie.id}: #{error.message}")
      @subtitle_error = true
    end
    @presenter = MovieShowPresenter.new(@movie)
  end

  def vocabulary
    @movie = Movie.find_by!(imdb_id: params[:id])
    @presenter = MovieVocabularyPresenter.new(@movie, requested_status: params[:status])
  end

  def lemmas
    @movie = Movie.find_by!(imdb_id: params[:id])
    @presenter = MovieLemmasPresenter.new(@movie, requested_status: params[:status])
  end

  def analyze_lemmas
    @movie = Movie.find_by!(imdb_id: params[:id])
    if @movie.subtitles.blank?
      redirect_to movie_path(@movie.imdb_id), alert: "Для цього фільму немає субтитрів для розбору."
      return
    end

    result = MovieLemmaAnalyzer.new(@movie).call
    redirect_to lemmas_movie_path(@movie.imdb_id), notice: "Розбір завершено: #{result[:lemma_count]} лем, #{result[:analyzed_occurrences]} появ слів."
  rescue StandardError => error
    Rails.logger.error("Lemma analysis failed for movie #{@movie&.id}: #{error.class}: #{error.message}")
    redirect_to movie_path(params[:id]), alert: "Не вдалося розібрати леми: #{error.message}"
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

  def api_unavailable
    render :error, status: :service_unavailable
  end
end
