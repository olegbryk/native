class UserLemmaStatusSync
  STATUSES = %w[unseen known unknown learning].freeze

  def self.update_word!(user_id:, word_id:, status:)
    validate_status!(status)

    UserWord.transaction do
      UserWord.find_or_initialize_by(user_id: user_id, word_id: word_id).update!(status: status)
      lemma_ids = WordLemma.where(word_id: word_id).distinct.pluck(:lemma_id)
      upsert_statuses(UserLemma, user_id, :lemma_id, lemma_ids, status)
    end
  end

  def self.update_lemma!(user_id:, lemma_id:, status:)
    validate_status!(status)

    UserLemma.transaction do
      UserLemma.find_or_initialize_by(user_id: user_id, lemma_id: lemma_id).update!(status: status)
      word_ids = WordLemma.where(lemma_id: lemma_id).distinct.pluck(:word_id)
      upsert_statuses(UserWord, user_id, :word_id, word_ids, status)
    end
  end

  # Call after adding or replacing word/lemma mappings so words already marked by
  # the user immediately contribute their latest status to the newly found lemmas.
  def self.sync_lemmas_for_words!(word_ids:)
    return if word_ids.empty?

    rows = UserWord.joins("INNER JOIN word_lemmas ON word_lemmas.word_id = user_words.word_id")
      .where(user_words: { word_id: word_ids })
      .order("user_words.updated_at", "user_words.id")
      .pluck("user_words.user_id", "word_lemmas.lemma_id", "user_words.status")

    latest = rows.each_with_object({}) { |(user_id, lemma_id, status), result| result[[ user_id, lemma_id ]] = status }
    latest.each do |(user_id, lemma_id), status|
      upsert_statuses(UserLemma, user_id, :lemma_id, [ lemma_id ], status)
    end
  end

  def self.validate_status!(status)
    raise ArgumentError, "Invalid vocabulary status" unless STATUSES.include?(status.to_s)
  end
  private_class_method :validate_status!

  def self.upsert_statuses(model, user_id, foreign_key, ids, status)
    return if ids.empty?

    timestamp = Time.current
    rows = ids.uniq.map do |id|
      { user_id: user_id, foreign_key => id, status: status, created_at: timestamp, updated_at: timestamp }
    end
    model.upsert_all(rows, unique_by: [ :user_id, foreign_key ], update_only: [ :status, :updated_at ])
  end
  private_class_method :upsert_statuses
end
