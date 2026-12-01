class AddIsNewToMovies < ActiveRecord::Migration[8.1]
  def change
    add_column :movies, :is_new, :boolean, null: false, default: false
  end
end
