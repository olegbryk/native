class MoviesController < ApplicationController
  skip_before_action :authenticate_user!, only: %i[index show]
  rescue_from SubdlSubtitles::ApiError, with: :api_unavailable

  def index
    return redirect_to root_path(request.query_parameters), status: :moved_permanently if request.path == movies_path

    @presenter = MoviesIndexPresenter.new(params: params, user_id: current_user&.id)
  end

  def search
    @query = params[:query].to_s.strip
    @search_results = @query.present? ? MovieTitleSearch.new.search(@query) : []
    annotate_existing_search_results
  rescue MovieTitleSearch::ApiError => error
    @search_results = []
    @search_error = error.message
  end

  def import_search_result
    query = params[:query].to_s
    attributes = MovieTitleSearch.new.movie_data(params[:tmdb_id])
    movie = Movie.find_by(imdb_id: attributes.fetch(:imdb_id))
    if movie
      MovieContentAnalysisJob.perform_later(movie.id) if movie.subtitles.present?
      return redirect_to(movie.movie_words.exists? ? vocabulary_movie_path(movie.imdb_id) : movie_path(movie.imdb_id))
    end

    subtitles = SubdlSubtitles.fetch(attributes.fetch(:imdb_id))
    if subtitles.blank?
      return redirect_to search_movies_path(query: query), alert: "No English subtitles were found for this movie."
    end

    Movie.transaction do
      Movie.where(is_new: true).update_all(is_new: false)
      movie = Movie.create!(attributes.merge(subtitles: subtitles, is_new: true, user_id: current_user.id))
      add_to_movie_queue!(movie)
    end
    MovieContentAnalysisJob.perform_later(movie.id)

    redirect_to movie_path(movie.imdb_id)
  rescue MovieTitleSearch::ApiError, SubdlSubtitles::ApiError => error
    redirect_to search_movies_path(query: query), alert: "Couldn't add movie: #{error.message}"
  end

  def show
    @movie = Movie.find_by!(imdb_id: params[:id])
    fallback_path = @movie.youtube_video.present? ? youtube_videos_path : root_path
    @return_to = safe_return_path(fallback_path)
    if current_user && @movie.movie_words.exists?
      return redirect_to vocabulary_movie_path(@movie.imdb_id, return_to: params[:return_to]), status: :moved_permanently
    end

    begin
      if current_user && @movie.subtitles.blank?
        subtitles = SubdlSubtitles.fetch(@movie.imdb_id)
        @movie.update!(subtitles: subtitles) if subtitles
      end
    rescue SubdlSubtitles::MissingApiKey
      @subtitle_key_missing = true
    rescue SubdlSubtitles::ApiError => error
      Rails.logger.warn("Subtitle download failed for movie #{@movie.id}: #{error.message}")
      @subtitle_error = true
    end
    if current_user && @movie.subtitles.present?
      @movie_idioms = @movie.movie_idioms.to_a
      idiom_statuses = UserIdiom.where(user_id: current_user.id, idiom_id: @movie_idioms.map(&:idiom_id))
        .pluck(:idiom_id, :status).to_h
      @unseen_idiom_count = @movie_idioms.count do |idiom|
        idiom_statuses.fetch(idiom.idiom_id, VocabularyStatus::DEFAULT) == VocabularyStatus::DEFAULT
      end
    end
    @presenter = MovieShowPresenter.new(@movie, user_id: current_user.id) if current_user
  end

  def vocabulary
    @movie = Movie.find_by!(imdb_id: params[:id])
    @return_to = safe_return_path(@movie.youtube_video.present? ? youtube_videos_path : root_path)
    @presenter = MovieVocabularyPresenter.new(@movie, requested_status: params[:status], user_id: current_user&.id)
  end

  def lemmas
    @movie = Movie.find_by!(imdb_id: params[:id])
    @return_to = safe_return_path(@movie.youtube_video.present? ? youtube_videos_path : root_path)
    @presenter = MovieLemmasPresenter.new(@movie, requested_status: params[:status], user_id: current_user.id)
  end

  def idioms
    @movie = Movie.find_by!(imdb_id: params[:id])
    @youtube_video = @movie.youtube_video
    @return_to = safe_return_path(@youtube_video.present? ? youtube_videos_path : root_path)
    @presenter = MovieIdiomsPresenter.new(
      movie: @movie,
      user_id: current_user.id,
      requested_status: params[:status]
    )
  end

  def analyze_lemmas
    @movie = Movie.find_by!(imdb_id: params[:id])
    if @movie.subtitles.blank?
      redirect_to movie_path(@movie.imdb_id), alert: "This movie has no subtitles to analyze."
      return
    end

    MovieLemmaAnalyzer.new(@movie).call
    redirect_to lemmas_movie_path(@movie.imdb_id, return_to: params[:return_to])
  rescue StandardError => error
    Rails.logger.error("Lemma analysis failed for movie #{@movie&.id}: #{error.class}: #{error.message}")
    redirect_to movie_path(params[:id], return_to: params[:return_to]), alert: "Couldn't analyze lemmas: #{error.message}"
  end

  private

  def annotate_existing_search_results
    return if @search_results.empty?

    local_movies = Movie.pluck(:id, :imdb_id, :title, :year).index_by do |_id, _imdb_id, title, year|
      [ title.to_s.strip.downcase, year.to_s[/\A\d{4}/] ]
    end
    search = MovieTitleSearch.new

    @search_results.each do |result|
      key = [ result[:title].to_s.strip.downcase, result[:year] ]
      local = local_movies[key]
      next unless local

      begin
        next unless search.imdb_id_for(result[:tmdb_id]) == local[1]

        movie = Movie.find(local[0])
        result[:movie] = movie
        result[:presenter] = MovieShowPresenter.new(movie, user_id: current_user.id)
      rescue MovieTitleSearch::ApiError => error
        Rails.logger.warn("Could not match TMDB result #{result[:tmdb_id]} to a local movie: #{error.message}")
      end
    end
  end

  def add_to_movie_queue!(movie)
    priority = MovieQueueEntry.maximum(:priority)
    count = priority ? MovieQueueEntry.where(priority: priority).count : 0
    if count >= 10
      priority = priority.to_i + 1
      position = 0
    else
      priority ||= 1
      position = MovieQueueEntry.where(priority: priority).maximum(:position).to_i + 1
    end

    MovieQueueEntry.create!(movie: movie, priority: priority, position: position)
  end

  def api_unavailable
    render :error, status: :service_unavailable
  end
end
