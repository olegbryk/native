class CreateMovies < ActiveRecord::Migration[8.1]
  def change
    create_table :movies do |t|
      t.string :imdb_id, null: false
      t.string :title, null: false
      t.string :year, null: false
      t.decimal :imdb_rating, precision: 3, scale: 1, null: false

      t.timestamps
    end

    add_index :movies, :imdb_id, unique: true
  end
end
