class UserWord < ApplicationRecord
  belongs_to :user
  belongs_to :word

  enum :status, VocabularyStatus::VALUES, default: VocabularyStatus::DEFAULT.to_sym
end
