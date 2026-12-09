require "set"

class RandomMovieQueueLoader
  Result = Struct.new(:added_count, :error, keyword_init: true)

  BATCH_SIZE = 10

  def call(user_id:)
    priority = MovieQueueEntry.maximum(:priority)
    current_batch_count = priority ? MovieQueueEntry.where(priority: priority).count : 0
    if current_batch_count >= BATCH_SIZE
      priority = priority.to_i + 1
      current_batch_count = 0
    end

    needed_count = BATCH_SIZE - current_batch_count
    movies = movies_with_subtitles(count: needed_count)
    if movies.empty?
      Movie.update_all(is_new: false)
      return Result.new(added_count: 0, error: @error || "No new movies found.")
    end

    movie_ids = []
    Movie.transaction do
      Movie.where(is_new: true).update_all(is_new: false)
      batch_priority = priority || 1
      movies.each_with_index do |movie_data, index|
        movie = Movie.find_or_initialize_by(imdb_id: movie_data.fetch(:imdb_id))
        movie.assign_attributes(movie_data.slice(:title, :year, :imdb_rating, :subtitles, :description, :poster_path).merge(user_id: movie.user_id || user_id))
        movie.is_new = true
        movie.save!
        MovieQueueEntry.create!(movie: movie, priority: batch_priority, position: current_batch_count + index)
        movie_ids << movie.id
      end
    end
    movie_ids.each { |movie_id| MovieContentAnalysisJob.perform_later(movie_id) }

    Result.new(added_count: movies.size, error: @error)
  end

  private

  def movies_with_subtitles(count:)
    selected = []
    seen_ids = MovieQueueEntry.joins(:movie).pluck("movies.imdb_id").to_set

    10.times do
      break if selected.size >= count

      RandomMovies.fetch(count: 10).each do |data|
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
    @error = if error.message.match?(/api_download_limit_exceeded|HTTP 429/i)
      "SubDL's free daily limit of 50 downloads has been reached."
    else
      error.message
    end
    selected
  end
end
