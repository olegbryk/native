class AddSubtitlesToMovies < ActiveRecord::Migration[8.1]
  def change
    add_column :movies, :subtitles, :text
  end
end
