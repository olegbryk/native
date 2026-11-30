class Movie < ApplicationRecord
  has_many :movie_queue_entries, dependent: :destroy

  around_save :without_subtitle_logging, if: :will_save_change_to_subtitles?

  validates :imdb_id, presence: true, uniqueness: true
  validates :title, :year, :imdb_rating, presence: true

  private

  def without_subtitle_logging
    ActiveRecord::Base.logger.silence { yield }
  end
end
