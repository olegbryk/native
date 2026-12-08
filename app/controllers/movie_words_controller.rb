class MovieWordsController < ApplicationController
  def occurrences
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    word = movie.words.find(params[:word_id])
    result = SubtitleExamplesFinder.new(movie.subtitles).call([ word.text ])
    examples = result.matching_examples.first(3)

    render json: { word: word.text, examples: examples }
  end

  def update
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    word_id = movie.movie_words.where(word_id: params[:word_id]).pick(:word_id)
    raise ActiveRecord::RecordNotFound unless word_id

    status = params.require(:status)
    raise ActionController::BadRequest unless VocabularyStatus::ASSIGNABLE.include?(status)

    UserLemmaStatusSync.update_word!(user_id: current_user.id, word_id: word_id, status: status)
    UserMovieActivity.record!(user_id: current_user.id, movie_id: movie.id)
    return_status = params[:return_status].presence
    return_status = VocabularyStatus::DEFAULT unless VocabularyStatus::ALL.include?(return_status)

    if request.format.json?
      counts = VocabularyStatus::ALL.index_with(0)
      counts[VocabularyStatus::DEFAULT] = movie.movie_words.count
      UserWord.where(user_id: current_user.id, word_id: movie.movie_words.select(:word_id)).group(:status).count
        .each { |word_status, count| counts[word_status] = count }
      counts[VocabularyStatus::DEFAULT] -= VocabularyStatus::ASSIGNABLE.sum { |word_status| counts.fetch(word_status) }
      render json: { counts: counts }
    else
      redirect_to vocabulary_movie_path(movie.imdb_id, status: return_status)
    end
  end
end
