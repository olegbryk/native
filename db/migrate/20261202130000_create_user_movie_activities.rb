class CreateUserMovieActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :user_movie_activities do |t|
      t.references :user, null: false, foreign_key: true
      t.references :movie, null: false, foreign_key: true
      t.datetime :last_studied_at, null: false
      t.timestamps
    end
    add_index :user_movie_activities, [ :user_id, :movie_id ], unique: true
  end
end
