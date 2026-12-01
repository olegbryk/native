class YoutubeVideo < ApplicationRecord
  YOUTUBE_ID_FORMAT = /\A[A-Za-z0-9_-]{11}\z/

  validates :video_id, presence: true, uniqueness: true, format: { with: YOUTUBE_ID_FORMAT }
  validates :title, :original_url, presence: true

  has_one :analysis_movie, class_name: "Movie", dependent: :destroy

  def embed_url
    "https://www.youtube-nocookie.com/embed/#{video_id}"
  end

  def create_analysis_movie!(subtitles)
    movie = analysis_movie || build_analysis_movie(
      imdb_id: "youtube_#{video_id}",
      title: title,
      year: "YouTube",
      imdb_rating: 0
    )
    movie.assign_attributes(title: title, subtitles: subtitles)
    movie.save!
    movie
  end
end
