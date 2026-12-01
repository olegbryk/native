class AddYoutubeVideoToMovies < ActiveRecord::Migration[8.1]
  def change
    add_reference :movies, :youtube_video, foreign_key: true, index: { unique: true }
  end
end
