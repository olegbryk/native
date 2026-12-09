class ProfilesController < ApplicationController
  def show
    @presenter = ProfilePresenter.new(user: current_user, params: params)
  end

  def entries
    @presenter = ProfilePresenter.new(user: current_user, params: params)
    html = render_to_string(
      partial: "profiles/entry",
      collection: @presenter.entries,
      as: :entry,
      locals: { list: @presenter.list },
      formats: [ :html ]
    )

    render json: {
      html: html,
      after_id: @presenter.next_cursor,
      has_more: @presenter.has_more,
      total_count: @presenter.total_count
    }
  end

  def update_word
    status = params.require(:status)
    raise ActionController::BadRequest unless VocabularyStatus::ASSIGNABLE.include?(status)

    user_word = current_user.user_words.find_by!(word_id: params[:word_id])
    UserLemmaStatusSync.update_word!(user_id: current_user.id, word_id: user_word.word_id, status: status)
    render_status_update("words")
  end

  def update_lemma
    status = params.require(:status)
    raise ActionController::BadRequest unless VocabularyStatus::ASSIGNABLE.include?(status)

    user_lemma = current_user.user_lemmas.find_by!(lemma_id: params[:lemma_id])
    UserLemmaStatusSync.update_lemma!(user_id: current_user.id, lemma_id: user_lemma.lemma_id, status: status)
    render_status_update("lemmas")
  end

  def update_idiom
    status = params.require(:status)
    raise ActionController::BadRequest unless VocabularyStatus::ASSIGNABLE.include?(status)

    current_user.user_idioms.find_by!(idiom_id: params[:idiom_id]).update!(status: status)
    render_status_update("idioms")
  end

  private

  def render_status_update(list)
    word_counts = status_counts(current_user.user_words)
    lemma_counts = status_counts(current_user.user_lemmas)
    idiom_counts = status_counts(current_user.user_idioms)
    total_words = word_counts.values.sum
    counts = { "lemmas" => lemma_counts, "idioms" => idiom_counts }.fetch(list, word_counts)

    render json: {
      counts: counts,
      profile: {
        word_counts: word_counts,
        total_words: total_words,
        total_lemmas: lemma_counts.values.sum,
        total_idioms: idiom_counts.values.sum,
        known_percent: total_words.zero? ? 0 : (word_counts.fetch("known") * 100.0 / total_words).round,
        status_widths: VocabularyStatus::ALL.index_with do |status|
          total_words.zero? ? (status == VocabularyStatus::DEFAULT ? 100 : 0) : word_counts.fetch(status) * 100.0 / total_words
        end
      }
    }
  end

  def status_counts(relation)
    grouped_counts = relation.where(status: VocabularyStatus::ALL).group(:status).count
    VocabularyStatus::ALL.index_with { |status| grouped_counts.fetch(status, 0) }
  end
end
