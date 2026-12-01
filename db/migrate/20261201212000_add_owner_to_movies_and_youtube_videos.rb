class AddOwnerToMoviesAndYoutubeVideos < ActiveRecord::Migration[8.1]
  def up
    add_reference :movies, :user, foreign_key: true
    add_reference :youtube_videos, :user, foreign_key: true

    execute "UPDATE movies SET user_id = 1"
    execute "UPDATE youtube_videos SET user_id = 1"

    change_column_null :movies, :user_id, false
    change_column_null :youtube_videos, :user_id, false
  end

  def down
    remove_reference :movies, :user, foreign_key: true
    remove_reference :youtube_videos, :user, foreign_key: true
  end
end
