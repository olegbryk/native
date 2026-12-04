xml.instruct! :xml, version: "1.0", encoding: "UTF-8"
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9" do
  [ root_path, youtube_videos_path, about_path, privacy_policy_path, terms_of_service_path ].each do |path|
    xml.url do
      xml.loc "#{@base_url}#{path}"
    end
  end

  @movies.find_each do |movie|
    xml.url do
      xml.loc "#{@base_url}#{movie_path(movie.imdb_id)}"
      xml.lastmod movie.updated_at.to_date.iso8601 if movie.updated_at
    end
  end

  @youtube_videos.find_each do |video|
    xml.url do
      xml.loc "#{@base_url}#{youtube_video_path(video)}"
      xml.lastmod video.updated_at.to_date.iso8601 if video.updated_at
    end
  end
end
