class MoviesController < ApplicationController
  rescue_from RandomMovies::ApiError, with: :api_unavailable

  def index
    @movies = RandomMovies.fetch
  end

  def show
    @movie = RandomMovies.find(params[:id])
    head :not_found unless @movie
  end

  private

  def api_unavailable
    render :error, status: :service_unavailable
  end
end
