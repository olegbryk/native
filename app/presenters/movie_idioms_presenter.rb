# frozen_string_literal: true

class MovieIdiomsPresenter
  attr_reader :movie, :status_filter, :idioms, :statuses, :status_counts

  def initialize(movie:, user_id:, requested_status:)
    @movie = movie
    @user_id = user_id
    @status_filter = VocabularyStatus::ALL.include?(requested_status) ? requested_status : VocabularyStatus::DEFAULT
    @all_idioms = MovieIdiomsAnalyzer.new(movie).call
    load_statuses
    load_counts
    load_idioms
  end

  private

  def load_statuses
    @statuses = UserIdiom.where(user_id: @user_id, idiom_id: @all_idioms.map(&:idiom_id))
      .pluck(:idiom_id, :status).to_h
  end

  def load_counts
    @status_counts = VocabularyStatus::ALL.index_with(0)
    @all_idioms.each do |idiom|
      status = @statuses.fetch(idiom.idiom_id, VocabularyStatus::DEFAULT)
      @status_counts[status] += 1
    end
  end

  def load_idioms
    @idioms = @all_idioms.select do |idiom|
      @statuses.fetch(idiom.idiom_id, VocabularyStatus::DEFAULT) == @status_filter
    end
  end
end
