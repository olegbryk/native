# frozen_string_literal: true

class MovieIdiomsController < ApplicationController
  def examples
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    movie_idiom = movie.movie_idioms.includes(:idiom).find_by!(idiom_id: params[:idiom_id])
    examples = SubtitleExamplesFinder.new(movie.subtitles).call([ movie_idiom.idiom.phrase ], limit: 3).matching_examples

    render json: { examples: examples }
  end

  def update
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    movie_idiom = movie.movie_idioms.find_by!(idiom_id: params[:idiom_id])
    status = params.require(:status)
    raise ActionController::BadRequest unless VocabularyStatus::ASSIGNABLE.include?(status)

    UserIdiom.find_or_initialize_by(user: current_user, idiom: movie_idiom.idiom).update!(status: status)
    UserMovieActivity.record!(user_id: current_user.id, movie_id: movie.id)

    presenter = MovieIdiomsPresenter.new(
      movie: movie,
      user_id: current_user.id,
      requested_status: VocabularyStatus::DEFAULT
    )
    render json: { counts: presenter.status_counts }
  end
end
