class YoutubeVideo < ApplicationRecord
  YOUTUBE_ID_FORMAT = /\A[A-Za-z0-9_-]{11}\z/

  belongs_to :user

  validates :video_id, presence: true, uniqueness: true, format: { with: YOUTUBE_ID_FORMAT }
  validates :title, :original_url, presence: true

  has_one :analysis_movie, class_name: "Movie", dependent: :destroy

  before_validation :normalize_text_encoding

  def embed_url
    "https://www.youtube-nocookie.com/embed/#{video_id}?autoplay=1&controls=0"
  end

  def create_analysis_movie!(subtitles)
    movie = analysis_movie || build_analysis_movie(
      imdb_id: "youtube_#{video_id}",
      title: title,
      year: "YouTube",
      imdb_rating: 0,
      user_id: user_id
    )
    movie.assign_attributes(title: title, subtitles: subtitles)
    movie.save!
    movie
  end

  private

  def normalize_text_encoding
    %i[video_id title original_url thumbnail_url description].each do |attribute|
      value = public_send(attribute)
      next if value.nil?

      public_send("#{attribute}=", value.dup.force_encoding(Encoding::UTF_8).scrub)
    end
  end
end
