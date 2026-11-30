class Movie < ApplicationRecord
  has_many :movie_queue_entries, dependent: :destroy

  validates :imdb_id, presence: true, uniqueness: true
  validates :title, :year, :imdb_rating, presence: true
end
