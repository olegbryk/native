# frozen_string_literal: true

class UserIdiom < ApplicationRecord
  belongs_to :user
  belongs_to :idiom

  enum :status, VocabularyStatus::VALUES, default: VocabularyStatus::DEFAULT.to_sym

  validates :status, presence: true
  validates :idiom_id, uniqueness: { scope: :user_id }
end
