# frozen_string_literal: true

module VocabularyStatus
  VALUES = {
    unseen: "unseen",
    known: "known",
    unknown: "unknown",
    learning: "learning"
  }.freeze

  ALL = VALUES.values.freeze
  ASSIGNABLE = ALL.drop(1).freeze
  DEFAULT = "unseen"
end
