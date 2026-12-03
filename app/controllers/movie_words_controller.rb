class MovieWordsController < ApplicationController
  require "cgi"

  def occurrences
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    word = movie.words.find(params[:word_id])
    pattern = Regexp.new("(?<![\\p{L}])#{Regexp.escape(word.text)}(?![\\p{L}])", Regexp::IGNORECASE)
    examples = movie.subtitles.to_s.split(/\r?\n\s*\r?\n/).filter_map do |block|
      lines = block.lines.map(&:strip).reject(&:empty?)
      timestamp_index = lines.index { |line| line.include?("-->") }
      next unless timestamp_index

      text = CGI.unescapeHTML(lines.drop(timestamp_index + 1).join(" ").gsub(/<[^>]*>/, " "))
      { time: lines[timestamp_index], text: text } if text.match?(pattern)
    end.first(3)

    render json: { word: word.text, examples: examples }
  end

  def update
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    word_id = movie.movie_words.where(word_id: params[:word_id]).pick(:word_id)
    raise ActiveRecord::RecordNotFound unless word_id

    status = params.require(:status)
    raise ActionController::BadRequest unless %w[known unknown learning].include?(status)

    UserLemmaStatusSync.update_word!(user_id: current_user.id, word_id: word_id, status: status)
    UserMovieActivity.record!(user_id: current_user.id, movie_id: movie.id)
    return_status = params[:return_status].presence
    return_status = "unseen" unless %w[unseen known unknown learning].include?(return_status)

    if request.format.json?
      counts = { "unseen" => movie.movie_words.count, "known" => 0, "unknown" => 0, "learning" => 0 }
      UserWord.where(user_id: current_user.id, word_id: movie.movie_words.select(:word_id)).group(:status).count
        .each { |word_status, count| counts[word_status] = count }
      counts["unseen"] -= %w[known unknown learning].sum { |word_status| counts.fetch(word_status) }
      render json: { counts: counts }
    else
      redirect_to vocabulary_movie_path(movie.imdb_id, status: return_status)
    end
  end
end
