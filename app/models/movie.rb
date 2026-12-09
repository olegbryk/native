class Movie < ApplicationRecord
  belongs_to :user
  has_many :movie_queue_entries, dependent: :destroy
  has_many :movie_words, dependent: :destroy
  has_many :movie_idioms, dependent: :destroy
  has_many :movie_lemma_words, dependent: :destroy
  has_many :user_movie_activities, dependent: :destroy
  has_many :words, through: :movie_words
  has_many :idioms, through: :movie_idioms
  has_many :lemmas, through: :movie_lemma_words
  belongs_to :youtube_video, optional: true

  around_save :without_subtitle_logging, if: :will_save_change_to_subtitles?
  after_save :sync_words!, if: :saved_change_to_subtitles?

  validates :imdb_id, presence: true, uniqueness: true
  validates :title, :year, :imdb_rating, presence: true

  def newly_added?
    created_at.present? && created_at >= 24.hours.ago
  end

  def sync_words!
    counts = SubtitleWordParser.call(subtitles)
    movie_words.delete_all
    return if counts.empty?

    counts.keys.each_slice(500) do |batch|
      Word.insert_all(batch.map { |text| { text: text } }, unique_by: :index_words_on_text)
    end

    counts.each_slice(500) do |batch|
      ids = Word.where(text: batch.map(&:first)).pluck(:text, :id).to_h
      MovieWord.insert_all!(batch.map { |text, frequency| { movie_id: id, word_id: ids.fetch(text), frequency: frequency } })
    end
  end

  private

  def without_subtitle_logging
    ActiveRecord::Base.logger.silence { yield }
  end
end
