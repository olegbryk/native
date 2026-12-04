class SitemapsController < ApplicationController
  skip_before_action :authenticate_user!

  def index
    @base_url = request.base_url
    @movies = Movie.select(:id, :imdb_id, :updated_at)
    @youtube_videos = YoutubeVideo.order(:id).select(:id, :updated_at)
  end

  def robots
    render plain: <<~ROBOTS
      User-agent: *
      Allow: /
      Disallow: /login
      Disallow: /profile
      Disallow: /movies/search
      Disallow: /movies/import_search_result
      Disallow: /movies/*/vocabulary
      Disallow: /movies/*/lemmas
      Disallow: /youtube_videos/*/fetch_subtitles

      Sitemap: #{request.base_url}/sitemap.xml
    ROBOTS
  end
end
