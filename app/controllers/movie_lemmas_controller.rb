class MovieLemmasController < ApplicationController
  def occurrences
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    result = MovieLemmaOccurrencesFinder.new(movie: movie, lemma_id: params[:lemma_id]).call
    render json: result
  end

  def update
    movie = Movie.find_by!(imdb_id: params[:movie_id])
    status = params.require(:status)
    raise ActionController::BadRequest unless VocabularyStatus::ALL.include?(status)

    MovieLemmaStatusUpdater.new(movie: movie, user: current_user, lemma_id: params[:lemma_id], status: status).call
    return_status = params[:return_status].presence
    return_status = VocabularyStatus::DEFAULT unless VocabularyStatus::ALL.include?(return_status)

    if request.format.json?
      counts = MovieLemmaStatusPresenter.new(movie: movie, user: current_user).counts
      render json: { counts: counts }
    else
      redirect_to lemmas_movie_path(movie.imdb_id, status: return_status)
    end
  end
end
