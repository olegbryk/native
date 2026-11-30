class UserWord < ApplicationRecord
  belongs_to :user
  belongs_to :word

  enum :status, { unseen: "unseen", known: "known", unknown: "unknown", learning: "learning" }, default: :unseen
end
