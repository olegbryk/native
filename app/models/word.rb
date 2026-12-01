class Word < ApplicationRecord
  has_many :movie_words, dependent: :destroy
  has_many :word_lemmas, dependent: :destroy
  has_many :movie_lemma_words, dependent: :destroy
  has_many :lemmas, through: :word_lemmas
  has_many :user_words, dependent: :destroy

  validates :text, presence: true, uniqueness: true
end
