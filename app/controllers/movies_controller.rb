require "digest"

class MoviesController < ApplicationController
  rescue_from RandomMovies::ApiError, with: :api_unavailable
  rescue_from SubdlSubtitles::ApiError, with: :api_unavailable

  def index
    @queue_entries = MovieQueueEntry.includes(:movie).order(priority: :desc, position: :asc).to_a
    @new_only = params[:filter] == "new"
    @queue_entries.select! { |entry| entry.movie.is_new? } if @new_only
    movie_ids = @queue_entries.map(&:movie_id)
    @movie_word_totals = MovieWord.where(movie_id: movie_ids).group(:movie_id).count
    @movie_word_status_counts = UserWord.joins(word: :movie_words)
      .where(user_id: 1, movie_words: { movie_id: movie_ids })
      .group("movie_words.movie_id", :status).count
    @movie_unknown_counts = @queue_entries.each_with_object({}) do |entry, counts|
      statuses = @movie_word_status_counts
      total = @movie_word_totals.fetch(entry.movie_id, 0)
      known = statuses.fetch([entry.movie_id, "known"], 0)
      marked_unknown = statuses.fetch([entry.movie_id, "unknown"], 0)
      learning = statuses.fetch([entry.movie_id, "learning"], 0)
      counts[entry.movie_id] = total - known - marked_unknown - learning
    end
    @lemma_analyzed_movie_ids = @queue_entries.filter_map do |entry|
      movie = entry.movie
      movie.id if movie.lemma_analysis_digest == Digest::SHA256.hexdigest(movie.subtitles.to_s)
    end
    @movie_lemma_totals = MovieLemmaWord.where(movie_id: @lemma_analyzed_movie_ids)
      .group(:movie_id).distinct.count(:lemma_id)
    @movie_lemma_status_counts = UserLemma.joins("INNER JOIN movie_lemma_words ON movie_lemma_words.lemma_id = user_lemmas.lemma_id")
      .where(user_id: 1, movie_lemma_words: { movie_id: @lemma_analyzed_movie_ids })
      .group("movie_lemma_words.movie_id", :status).distinct.count("user_lemmas.lemma_id")
    @movie_lemma_unseen_counts = @lemma_analyzed_movie_ids.index_with do |movie_id|
      total = @movie_lemma_totals.fetch(movie_id, 0)
      statuses = @movie_lemma_status_counts
      total - statuses.fetch([ movie_id, "known" ], 0) - statuses.fetch([ movie_id, "unknown" ], 0) - statuses.fetch([ movie_id, "learning" ], 0)
    end
    case params[:sort]
    when "unknown_count"
      @queue_entries.sort_by! { |entry| [@movie_word_totals.fetch(entry.movie_id, 0).zero? ? 1 : 0, @movie_unknown_counts.fetch(entry.movie_id), entry.priority * -1, entry.position] }
    when "unknown_percentage"
      @queue_entries.sort_by! do |entry|
        total = @movie_word_totals.fetch(entry.movie_id, 0)
        [total.zero? ? 1 : 0, total.zero? ? 0 : @movie_unknown_counts.fetch(entry.movie_id).to_f / total, entry.priority * -1, entry.position]
      end
    when "unknown_lemma_count"
      @queue_entries.sort_by! do |entry|
        analyzed = @lemma_analyzed_movie_ids.include?(entry.movie_id)
        [analyzed ? 0 : 1, @movie_lemma_unseen_counts.fetch(entry.movie_id, 0), entry.priority * -1, entry.position]
      end
    else
      @queue_entries.sort_by! { |entry| [entry.movie.is_new? ? 0 : 1, entry.priority * -1, entry.position] }
    end
    @sort = params[:sort].presence_in(%w[unknown_count unknown_percentage unknown_lemma_count])
  end

  def show
    @movie = Movie.find_by!(imdb_id: params[:id])
    unless @movie.subtitles.present?
      subtitles = SubdlSubtitles.fetch(@movie.imdb_id)
      @movie.update!(subtitles: subtitles) if subtitles
    end
    load_word_counts
    load_lemma_summary
  rescue SubdlSubtitles::MissingApiKey
    @subtitle_key_missing = true
    load_word_counts
    load_lemma_summary
  rescue SubdlSubtitles::ApiError => error
    Rails.logger.warn("Subtitle download failed for movie #{@movie.id}: #{error.message}")
    @subtitle_error = true
    load_word_counts
    load_lemma_summary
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

  def lemmas
    @movie = Movie.find_by!(imdb_id: params[:id])
    @lemma_groups = @movie.movie_lemma_words.includes(:lemma, :word).to_a
      .group_by(&:lemma_id)
      .map { |_lemma_id, rows| { lemma: rows.first.lemma, rows: rows, frequency: rows.sum(&:frequency) } }
      .sort_by { |group| [ -group[:frequency], group[:lemma].text ] }
    @exact_word_count = @movie.movie_words.count
    @lemma_count = @lemma_groups.length
    @reduction_count = [ @exact_word_count - @lemma_count, 0 ].max
    @reduction_percent = @exact_word_count.zero? ? 0 : (@reduction_count * 100.0 / @exact_word_count).round(1)
    total_occurrences = @movie.movie_words.sum(:frequency)
    analyzed_occurrences = @movie.movie_lemma_words.sum(:frequency)
    @coverage_percent = total_occurrences.zero? ? 0 : (analyzed_occurrences * 100.0 / total_occurrences).round(1)
    @analysis_current = @movie.lemma_analysis_digest == Digest::SHA256.hexdigest(@movie.subtitles.to_s)
    @lemma_statuses = UserLemma.where(user_id: 1, lemma_id: @lemma_groups.map { |group| group[:lemma].id }).pluck(:lemma_id, :status).to_h
    @lemma_counts = lemma_status_counts(@lemma_groups.map { |group| group[:lemma].id }, @lemma_statuses)
    @status_filter = params[:status].presence_in(UserLemmaStatusSync::STATUSES) || "unseen"
    @visible_lemma_groups = @lemma_groups.select { |group| (@lemma_statuses[group[:lemma].id] || "unseen") == @status_filter }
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

  def load_word_counts
    @word_counts = { total: @movie.movie_words.count, known: 0, unknown: 0, learning: 0 }
    statuses = UserWord.where(user_id: 1, word_id: @movie.movie_words.select(:word_id)).group(:status).count
    %w[known unknown learning].each { |status| @word_counts[status.to_sym] = statuses.fetch(status, 0) }
    @word_counts[:unseen] = @word_counts[:total] - @word_counts.values_at(:known, :unknown, :learning).sum
  end

  def load_lemma_summary
    @lemma_analysis_current = @movie.lemma_analysis_digest == Digest::SHA256.hexdigest(@movie.subtitles.to_s)
    if @lemma_analysis_current
      lemma_ids = @movie.movie_lemma_words.select(:lemma_id)
      @lemma_count = @movie.movie_lemma_words.distinct.count(:lemma_id)
      @lemma_statuses = UserLemma.where(user_id: 1, lemma_id: lemma_ids).pluck(:lemma_id, :status).to_h
      @lemma_counts = lemma_status_counts(@movie.movie_lemma_words.distinct.pluck(:lemma_id), @lemma_statuses)
    end
    @lemma_count ||= 0
    @lemma_reduction_count = [ @word_counts[:total] - @lemma_count, 0 ].max
    @lemma_reduction_percent = @word_counts[:total].zero? ? 0 : (@lemma_reduction_count * 100.0 / @word_counts[:total]).round(1)
  end

  def lemma_status_counts(lemma_ids, statuses)
    total = lemma_ids.uniq.size
    counts = { "unseen" => 0, "known" => 0, "unknown" => 0, "learning" => 0 }
    statuses.each_value { |status| counts[status] += 1 }
    counts["unseen"] = total - counts.values_at("known", "unknown", "learning").sum
    counts
  end

  def api_unavailable
    render :error, status: :service_unavailable
  end
end
