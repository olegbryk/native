class MovieLemmasController < ApplicationController
  require "cgi"

  def occurrences
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    movie_lemma = movie.movie_lemma_words.includes(:lemma, :word).where(lemma_id: params[:lemma_id]).to_a
    raise ActiveRecord::RecordNotFound if movie_lemma.empty?

    lemma = movie_lemma.first.lemma
    forms = movie_lemma.map { |row| row.word.text }.uniq
    examples_by_form, matching_examples = subtitle_examples_by_form(movie, forms)
    examples = forms.filter_map { |form| examples_by_form[form] }.uniq
    matching_examples.each do |example|
      break if examples.length >= 3

      examples << example unless examples.include?(example)
    end

    render json: { word: lemma.text, terms: forms, examples: examples }
  end

  def update
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    lemma_id = movie.movie_lemma_words.where(lemma_id: params[:lemma_id]).pick(:lemma_id)
    raise ActiveRecord::RecordNotFound unless lemma_id

    status = params.require(:status)
    raise ActionController::BadRequest unless UserLemmaStatusSync::STATUSES.include?(status)

    UserLemmaStatusSync.update_lemma!(user_id: current_user.id, lemma_id: lemma_id, status: status)
    UserMovieActivity.record!(user_id: current_user.id, movie_id: movie.id)
    return_status = params[:return_status].presence
    return_status = "unseen" unless UserLemmaStatusSync::STATUSES.include?(return_status)

    if request.format.json?
      lemma_ids = movie.movie_lemma_words.select(:lemma_id).distinct
      counts = UserLemmaStatusSync::STATUSES.index_with(0)
      UserLemma.where(user_id: current_user.id, lemma_id: lemma_ids).group(:status).count
        .each { |lemma_status, count| counts[lemma_status] = count }
      counts["unseen"] = lemma_ids.count - %w[known unknown learning].sum { |lemma_status| counts.fetch(lemma_status) }
      render json: { counts: counts }
    else
      redirect_to lemmas_movie_path(movie.imdb_id, status: return_status)
    end
  end

  private

  def subtitle_examples_by_form(movie, forms)
    patterns = forms.to_h do |form|
      [ form, Regexp.new("(?<![\\p{L}])#{Regexp.escape(form)}(?![\\p{L}])", Regexp::IGNORECASE) ]
    end
    examples_by_form = {}
    matching_examples = []

    movie.subtitles.to_s.split(/\r?\n\s*\r?\n/).each do |block|
      lines = block.lines.map(&:strip).reject(&:empty?)
      timestamp_index = lines.index { |line| line.include?("-->") }
      next unless timestamp_index

      text = CGI.unescapeHTML(lines.drop(timestamp_index + 1).join(" ").gsub(/<[^>]*>/, " "))
      example = { time: lines[timestamp_index], text: text }
      matched_forms = patterns.select { |_form, pattern| text.match?(pattern) }.keys
      next if matched_forms.empty?

      matching_examples << example
      matched_forms.each { |form| examples_by_form[form] ||= example }
    end

    [ examples_by_form, matching_examples ]
  end
end
