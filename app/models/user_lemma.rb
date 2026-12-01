class UserLemma < ApplicationRecord
  belongs_to :user
  belongs_to :lemma

  enum :status, { unseen: "unseen", known: "known", unknown: "unknown", learning: "learning" }, default: :unseen

  validates :status, presence: true
  validates :lemma_id, uniqueness: { scope: :user_id }
end
