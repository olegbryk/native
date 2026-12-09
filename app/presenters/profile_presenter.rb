class ProfilePresenter
  PER_PAGE = 500

  attr_reader :list, :status_filter, :word_counts, :lemma_counts, :idiom_counts, :total_words, :total_lemmas,
    :known_percent, :entries, :total_count, :has_more, :next_cursor

  def initialize(user:, params:)
    @user = user
    @list = %w[lemmas idioms].include?(params[:list]) ? params[:list] : "words"
    @status_filter = VocabularyStatus::ALL.include?(params[:status]) ? params[:status] : "known"
    load_counts
    load_entries(params[:after_id])
  end

  def status_width(status)
    return status == VocabularyStatus::DEFAULT ? 100 : 0 if total_words.zero?

    word_counts.fetch(status) * 100.0 / total_words
  end

  def status_percent(status)
    status_width(status).round
  end

  private

  def load_counts
    @word_counts = counts_for(@user.user_words)
    @lemma_counts = counts_for(@user.user_lemmas)
    @idiom_counts = counts_for(@user.user_idioms)
    @total_words = @word_counts.values.sum
    @total_lemmas = @lemma_counts.values.sum
    @known_percent = @total_words.zero? ? 0 : (@word_counts.fetch("known") * 100.0 / @total_words).round
  end

  def counts_for(relation)
    counts = relation.where(status: VocabularyStatus::ALL).group(:status).count
    VocabularyStatus::ALL.index_with { |status| counts.fetch(status, 0) }
  end

  def load_entries(after_id)
    relation = filtered_entries
    @total_count = relation.count
    relation = lemma_entries_with_forms_count(relation) if @list == "lemmas"
    cursor = parse_cursor(after_id)
    relation = apply_cursor(relation, cursor) if cursor
    batch = relation.order(Arel.sql(ordering_sql)).limit(PER_PAGE + 1).to_a
    @has_more = batch.length > PER_PAGE
    @entries = batch.first(PER_PAGE)
    @next_cursor = cursor_for(@entries.last)
  end

  def filtered_entries
    user_entries.includes(entry_association)
      .where(status: status_filter)
  end

  def user_entries
    { "lemmas" => @user.user_lemmas, "idioms" => @user.user_idioms }.fetch(@list, @user.user_words)
  end

  def association_name
    { "lemmas" => "user_lemmas", "idioms" => "user_idioms" }.fetch(@list, "user_words")
  end

  def entry_association
    return { idiom: :idiom_senses } if @list == "idioms"

    @list == "lemmas" ? { lemma: :words } : :word
  end

  def lemma_entries_with_forms_count(relation)
    word_count = WordLemma.where("word_lemmas.lemma_id = user_lemmas.lemma_id")
      .select("COUNT(DISTINCT word_lemmas.word_id)").to_sql
    relation.select("user_lemmas.*, (#{word_count}) AS lemma_forms_count")
  end

  def parse_cursor(value)
    return if value.blank?
    return Integer(value, exception: false) unless @list == "lemmas"

    forms_count, id = value.split(":", 2).map { |part| Integer(part, exception: false) }
    [ forms_count, id ] if forms_count && id
  end

  def apply_cursor(relation, cursor)
    return relation.where("#{association_name}.id > ?", cursor) unless @list == "lemmas"

    forms_count, id = cursor
    word_count = WordLemma.where("word_lemmas.lemma_id = user_lemmas.lemma_id")
      .select("COUNT(DISTINCT word_lemmas.word_id)").to_sql
    relation.where("(#{word_count}) < ? OR ((#{word_count}) = ? AND user_lemmas.lemma_id > ?)", forms_count, forms_count, id)
  end

  def ordering_sql
    return "(lemma_forms_count) DESC, user_lemmas.lemma_id ASC" if @list == "lemmas"

    "#{association_name}.id ASC"
  end

  def cursor_for(entry)
    return unless entry
    return "#{entry.lemma_forms_count}:#{entry.lemma_id}" if @list == "lemmas"

    entry.id
  end
end
