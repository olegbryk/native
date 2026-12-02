class ProfilesController < ApplicationController
  STATUSES = %w[known unknown learning].freeze

  def show
    @list = params[:list] == "lemmas" ? "lemmas" : "words"
    @status_filter = STATUSES.include?(params[:status]) ? params[:status] : "known"
    @word_counts = current_user.user_words.where(status: STATUSES).group(:status).count
    @word_counts = STATUSES.index_with { |status| @word_counts.fetch(status, 0) }
    @total_words = @word_counts.values.sum
    @known_percent = @total_words.zero? ? 0 : (@word_counts.fetch("known", 0) * 100.0 / @total_words).round
    @lemma_counts = current_user.user_lemmas.where(status: STATUSES).group(:status).count
    @lemma_counts = STATUSES.index_with { |status| @lemma_counts.fetch(status, 0) }
    @total_lemmas = @lemma_counts.values.sum
    relation = @list == "lemmas" ? current_user.user_lemmas.includes(:lemma).where(status: @status_filter).order("lemmas.text COLLATE NOCASE").references(:lemma) : current_user.user_words.includes(:word).where(status: @status_filter).order("words.text COLLATE NOCASE").references(:word)
    @pagination = ListPagination.new(page: params[:page], total_count: relation.count, per_page: 500)
    @entries = relation.offset(@pagination.offset).limit(@pagination.per_page).to_a
  end

  def update_word
    status = params.require(:status)
    raise ActionController::BadRequest unless STATUSES.include?(status)

    user_word = current_user.user_words.find_by!(word_id: params[:word_id])
    UserLemmaStatusSync.update_word!(user_id: current_user.id, word_id: user_word.word_id, status: status)
    return_status = STATUSES.include?(params[:return_status]) ? params[:return_status] : status
    redirect_to profile_path(list: "words", status: return_status)
  end

  def update_lemma
    status = params.require(:status)
    raise ActionController::BadRequest unless STATUSES.include?(status)

    user_lemma = current_user.user_lemmas.find_by!(lemma_id: params[:lemma_id])
    UserLemmaStatusSync.update_lemma!(user_id: current_user.id, lemma_id: user_lemma.lemma_id, status: status)
    return_status = STATUSES.include?(params[:return_status]) ? params[:return_status] : status
    redirect_to profile_path(list: "lemmas", status: return_status)
  end
end
