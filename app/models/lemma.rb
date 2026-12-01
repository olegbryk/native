class Lemma < ApplicationRecord
  has_many :word_lemmas, dependent: :destroy
  has_many :movie_lemma_words, dependent: :destroy
  has_many :user_lemmas, dependent: :destroy
  has_many :words, through: :word_lemmas
  has_many :users, through: :user_lemmas

  validates :text, presence: true, uniqueness: true
end
