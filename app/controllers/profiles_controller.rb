class ProfilesController < ApplicationController
  STATUSES = %w[known unknown learning].freeze

  def show
    @presenter = ProfilePresenter.new(user: current_user, params: params)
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
