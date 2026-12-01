class MovieLemmasController < ApplicationController
  require "cgi"

  def occurrences
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    movie_lemma = movie.movie_lemma_words.includes(:lemma, :word).where(lemma_id: params[:lemma_id]).to_a
    raise ActiveRecord::RecordNotFound if movie_lemma.empty?

    lemma = movie_lemma.first.lemma
    forms = movie_lemma.map { |row| row.word.text }.uniq
    pattern = Regexp.new("(?<![\\p{L}])(?:#{forms.map { |form| Regexp.escape(form) }.join('|')})(?![\\p{L}])", Regexp::IGNORECASE)
    examples = movie.subtitles.to_s.split(/\r?\n\s*\r?\n/).filter_map do |block|
      lines = block.lines.map(&:strip).reject(&:empty?)
      timestamp_index = lines.index { |line| line.include?("-->") }
      next unless timestamp_index

      text = CGI.unescapeHTML(lines.drop(timestamp_index + 1).join(" ").gsub(/<[^>]*>/, " "))
      { time: lines[timestamp_index], text: text } if text.match?(pattern)
    end.first(3)

    render json: { word: lemma.text, terms: forms, examples: examples }
  end

  def update
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    lemma_id = movie.movie_lemma_words.where(lemma_id: params[:lemma_id]).pick(:lemma_id)
    raise ActiveRecord::RecordNotFound unless lemma_id

    status = params.require(:status)
    raise ActionController::BadRequest unless UserLemmaStatusSync::STATUSES.include?(status)

    UserLemmaStatusSync.update_lemma!(user_id: 1, lemma_id: lemma_id, status: status)
    return_status = params[:return_status].presence
    return_status = "unseen" unless UserLemmaStatusSync::STATUSES.include?(return_status)

    redirect_to lemmas_movie_path(movie.imdb_id, status: return_status), notice: "Статус леми й пов’язаних форм збережено."
  end
end
