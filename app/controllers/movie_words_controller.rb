class MovieWordsController < ApplicationController
  def update
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    word_id = movie.movie_words.where(word_id: params[:word_id]).pick(:word_id)
    raise ActiveRecord::RecordNotFound unless word_id

    status = params.require(:status)
    raise ActionController::BadRequest unless %w[known unknown].include?(status)

    UserWord.find_or_initialize_by(user_id: 1, word_id: word_id).update!(status: status)
    redirect_to vocabulary_movie_path(movie.imdb_id), notice: "Статус слова збережено."
  end
end
