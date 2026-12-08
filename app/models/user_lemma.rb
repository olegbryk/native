class UserLemma < ApplicationRecord
  belongs_to :user
  belongs_to :lemma

  enum :status, VocabularyStatus::VALUES, default: VocabularyStatus::DEFAULT.to_sym

  validates :status, presence: true
  validates :lemma_id, uniqueness: { scope: :user_id }
end
