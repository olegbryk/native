class SitemapsController < ApplicationController
  skip_before_action :authenticate_user!

  def index
    @base_url = request.base_url
    youtube_movie_ids = YoutubeVideo.where.not(analysis_movie_id: nil).select(:analysis_movie_id)
    @movies = Movie.where.not(id: youtube_movie_ids).select(:id, :imdb_id, :updated_at)
    @movie_ids_with_words = MovieWord.distinct.pluck(:movie_id).index_with(true)
    @youtube_videos = YoutubeVideo.includes(:analysis_movie).order(:id).select(:id, :analysis_movie_id, :updated_at)
  end

  def robots
    render plain: <<~ROBOTS
      User-agent: *
      Allow: /
      Disallow: /login
      Disallow: /profile
      Disallow: /movies/search
      Disallow: /movies/import_search_result
      Disallow: /movies/*/lemmas
      Disallow: /movies/*/idioms
      Disallow: /movies/*/lemmas/*/occurrences
      Disallow: /movies/*/vocabulary/*/occurrences
      Disallow: /youtube_videos/*/fetch_subtitles

      Sitemap: #{request.base_url}/sitemap.xml
    ROBOTS
  end
end
