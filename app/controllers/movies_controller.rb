class MoviesController < ApplicationController
  rescue_from RandomMovies::ApiError, with: :api_unavailable

  def index
    priority = MovieQueueEntry.maximum(:priority)
    @queue_entries = if priority
      MovieQueueEntry.includes(:movie).where(priority: priority).order(:position)
    else
      []
    end
  end

  def show
    @movie = Movie.find_by!(imdb_id: params[:id])
    return if @movie.subtitles.present?

    subtitles = SubdlSubtitles.fetch(@movie.imdb_id)
    @movie.update!(subtitles: subtitles) if subtitles
  rescue SubdlSubtitles::MissingApiKey
    @subtitle_key_missing = true
  rescue SubdlSubtitles::ApiError => error
    Rails.logger.warn("Subtitle download failed for movie #{@movie.id}: #{error.message}")
    @subtitle_error = true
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

  def api_unavailable
    render :error, status: :service_unavailable
  end
end
