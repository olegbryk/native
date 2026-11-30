class Word < ApplicationRecord
  has_many :movie_words, dependent: :destroy
  has_many :user_words, dependent: :destroy

  validates :text, presence: true, uniqueness: true
end
