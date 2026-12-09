class SitemapsController < ApplicationController
  skip_before_action :authenticate_user!

  def index
    @base_url = request.base_url
    @movies = Movie.where(youtube_video_id: nil).select(:id, :imdb_id, :updated_at)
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
      Disallow: /movies/*/lemmas
      Disallow: /movies/*/idioms
      Disallow: /movies/*/lemmas/*/occurrences
      Disallow: /movies/*/vocabulary/*/occurrences
      Disallow: /youtube_videos/*/fetch_subtitles

      Sitemap: #{request.base_url}/sitemap.xml
    ROBOTS
  end
end
