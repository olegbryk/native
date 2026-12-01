class MovieLemmaWord < ApplicationRecord
  belongs_to :movie
  belongs_to :word
  belongs_to :lemma

  validates :frequency, numericality: { only_integer: true, greater_than: 0 }
end
