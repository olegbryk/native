require "digest"

class MovieLemmasPresenter
  STATUSES = UserLemmaStatusSync::STATUSES
  STATUS_COUNTS = %w[known unknown learning].freeze

  attr_reader :movie, :lemma_groups, :exact_word_count, :lemma_count, :reduction_count,
    :coverage_percent, :lemma_statuses, :lemma_counts, :status_filter, :visible_lemma_groups

  def initialize(movie, requested_status:, user_id: 1)
    @movie = movie
    @user_id = user_id
    @status_filter = requested_status.presence_in(STATUSES) || "unseen"
    load_groups
    load_summary
    load_statuses
    @visible_lemma_groups = lemma_groups.select do |group|
      (lemma_statuses[group[:lemma].id] || "unseen") == status_filter
    end
  end

  def analysis_current?
    @analysis_current
  end

  def reduction_percent
    return 0 if exact_word_count.zero?

    (reduction_count * 100.0 / exact_word_count).round(1)
  end

  private

  def load_groups
    @lemma_groups = movie.movie_lemma_words.includes(:lemma, :word).to_a
      .group_by(&:lemma_id)
      .map { |_lemma_id, rows| { lemma: rows.first.lemma, rows: rows, frequency: rows.sum(&:frequency) } }
      .sort_by { |group| [ -group[:frequency], group[:lemma].text ] }
  end

  def load_summary
    @exact_word_count = movie.movie_words.count
    @lemma_count = lemma_groups.length
    @reduction_count = [ exact_word_count - lemma_count, 0 ].max
    @analysis_current = movie.lemma_analysis_digest == Digest::SHA256.hexdigest(movie.subtitles.to_s)
    total_occurrences = movie.movie_words.sum(:frequency)
    analyzed_occurrences = movie.movie_lemma_words.sum(:frequency)
    @coverage_percent = total_occurrences.zero? ? 0 : (analyzed_occurrences * 100.0 / total_occurrences).round(1)
  end

  def load_statuses
    lemma_ids = lemma_groups.map { |group| group[:lemma].id }
    @lemma_statuses = UserLemma.where(user_id: @user_id, lemma_id: lemma_ids).pluck(:lemma_id, :status).to_h
    counts = STATUS_COUNTS.to_h do |status|
      [ status, lemma_statuses.values.count(status) ]
    end
    counts["unseen"] = lemma_count - STATUS_COUNTS.sum { |status| counts.fetch(status) }
    @lemma_counts = counts
  end
end
