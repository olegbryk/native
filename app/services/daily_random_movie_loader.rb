require "set"

class DailyRandomMovieLoader
  Result = Struct.new(:added_count, :error, keyword_init: true)

  DAILY_SUBTITLE_DOWNLOAD_LIMIT = 50
  MANUAL_DOWNLOAD_RESERVE = 5
  AUTO_IMPORT_LIMIT = DAILY_SUBTITLE_DOWNLOAD_LIMIT - MANUAL_DOWNLOAD_RESERVE
  OWNER_USER_ID = 1
  DISCOVERY_BATCH_SIZE = 10
  MAX_DISCOVERY_BATCHES = 10

  class QuotaWindowEnded < StandardError; end

  def call
    user = User.find_by(id: OWNER_USER_ID)
    return Result.new(added_count: 0, error: "User #{OWNER_USER_ID} does not exist.") unless user

    day_start = Time.now.utc.beginning_of_day
    day_end = day_start + 1.day
    added_count = 0
    seen_ids = Set.new

    MAX_DISCOVERY_BATCHES.times do
      break unless import_capacity?(day_start, day_end)
      ensure_quota_window_open!(day_end)

      candidates = RandomMovies.fetch(count: DISCOVERY_BATCH_SIZE, allow_partial: true)
      break if candidates.empty?
      candidates.each do |movie_data|
        break unless import_capacity?(day_start, day_end)
        ensure_quota_window_open!(day_end)

        imdb_id = movie_data.fetch(:imdb_id)
        next unless seen_ids.add?(imdb_id)
        next if Movie.exists?(imdb_id: imdb_id)

        subtitles = SubdlSubtitles.new.fetch(imdb_id, before_download: -> { ensure_quota_window_open!(day_end) })
        next if subtitles.blank?

        movie = persist_movie!(movie_data, subtitles, user)
        next unless movie

        MovieLemmaAnalyzer.new(movie).call
        MovieContentAnalysisJob.perform_later(movie.id)
        added_count += 1
        Rails.logger.info("Daily random movie import added and analyzed #{movie.imdb_id}: #{movie.title}")
      end
    end

    Result.new(added_count: added_count)
  rescue QuotaWindowEnded
    Result.new(added_count: added_count || 0, error: "UTC daily quota window ended; stopped before the next subtitle download.")
  rescue RandomMovies::ApiError, SubdlSubtitles::ApiError => error
    Rails.logger.warn("Daily random movie import stopped after adding #{added_count || 0} movie(s): #{error.message}")
    Result.new(added_count: added_count || 0, error: error.message)
  end

  private

  def import_capacity?(day_start, day_end)
    imported_today = Movie.where(created_at: day_start...day_end).count
    imported_today < AUTO_IMPORT_LIMIT
  end

  def ensure_quota_window_open!(day_end)
    raise QuotaWindowEnded if Time.now.utc >= day_end
  end

  def persist_movie!(movie_data, subtitles, user)
    movie = nil
    Movie.transaction do
      Movie.where(is_new: true).update_all(is_new: false)
      movie = Movie.create!(movie_data.slice(:title, :year, :imdb_rating, :imdb_id, :description, :poster_path).merge(
        subtitles: subtitles,
        is_new: true,
        user_id: user.id
      ))
      add_to_movie_queue!(movie)
    end
    movie
  rescue ActiveRecord::RecordNotUnique
    Rails.logger.info("Daily random movie import skipped duplicate #{movie_data[:imdb_id]}")
    nil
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
end
