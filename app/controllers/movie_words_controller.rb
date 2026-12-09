class MovieWordsController < ApplicationController
  skip_before_action :authenticate_user!, only: :occurrences

  def occurrences
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    word = movie.words.find(params[:word_id])
    examples = SubtitleExamplesFinder.new(movie.subtitles).call([ word.text ], limit: 3).matching_examples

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
    counts = VocabularyStatus::ALL.index_with(0)
    counts[VocabularyStatus::DEFAULT] = movie.movie_words.count
    UserWord.where(user_id: current_user.id, word_id: movie.movie_words.select(:word_id)).group(:status).count
      .each { |word_status, count| counts[word_status] = count }
    counts[VocabularyStatus::DEFAULT] -= VocabularyStatus::ASSIGNABLE.sum { |word_status| counts.fetch(word_status) }
    render json: { counts: counts }
  end
end
