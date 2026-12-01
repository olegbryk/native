class Lemma < ApplicationRecord
  has_many :word_lemmas, dependent: :destroy
  has_many :movie_lemma_words, dependent: :destroy
  has_many :words, through: :word_lemmas

  validates :text, presence: true, uniqueness: true
end
