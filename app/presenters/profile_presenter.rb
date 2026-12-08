class ProfilePresenter
  STATUSES = UserLemmaStatusSync::STATUSES
  PER_PAGE = 500

  attr_reader :list, :status_filter, :word_counts, :lemma_counts, :total_words, :total_lemmas,
    :known_percent, :entries, :pagination

  def initialize(user:, params:)
    @user = user
    @list = params[:list] == "lemmas" ? "lemmas" : "words"
    @status_filter = STATUSES.include?(params[:status]) ? params[:status] : "known"
    load_counts
    load_entries(params[:page])
  end

  def status_width(status)
    return 0 if total_words.zero?

    word_counts.fetch(status) * 100.0 / total_words
  end

  def status_percent(status)
    status_width(status).round
  end

  private

  def load_counts
    @word_counts = counts_for(@user.user_words)
    @lemma_counts = counts_for(@user.user_lemmas)
    @total_words = @word_counts.values.sum
    @total_lemmas = @lemma_counts.values.sum
    @known_percent = @total_words.zero? ? 0 : (@word_counts.fetch("known") * 100.0 / @total_words).round
  end

  def counts_for(relation)
    counts = relation.where(status: STATUSES).group(:status).count
    STATUSES.index_with { |status| counts.fetch(status, 0) }
  end

  def load_entries(page)
    relation = filtered_entries
    @pagination = ListPagination.new(page: page, total_count: relation.count, per_page: PER_PAGE)
    @entries = relation.offset(pagination.offset).limit(pagination.per_page).to_a
  end

  def filtered_entries
    association = @list == "lemmas" ? @user.user_lemmas : @user.user_words
    association.includes(@list == "lemmas" ? :lemma : :word)
      .where(status: status_filter)
      .order("#{@list}.text COLLATE NOCASE")
      .references(@list == "lemmas" ? :lemma : :word)
  end
end
