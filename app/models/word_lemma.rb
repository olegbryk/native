class WordLemma < ApplicationRecord
  belongs_to :word
  belongs_to :lemma

  validates :part_of_speech, presence: true
  validates :part_of_speech, uniqueness: { scope: [ :word_id, :lemma_id ] }
end
