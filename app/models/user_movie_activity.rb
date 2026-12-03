class UserMovieActivity < ApplicationRecord
  belongs_to :user
  belongs_to :movie

  def self.record!(user_id:, movie_id:)
    timestamp = Time.current
    upsert_all(
      [ { user_id: user_id, movie_id: movie_id, last_studied_at: timestamp, created_at: timestamp, updated_at: timestamp } ],
      unique_by: :index_user_movie_activities_on_user_id_and_movie_id,
      update_only: [ :last_studied_at, :updated_at ]
    )
  end
end
