require "digest"

class YoutubeVideosController < ApplicationController
  def index
    videos = YoutubeVideo.includes(:analysis_movie).order(created_at: :desc).to_a
    @presenter = YoutubeVideosIndexPresenter.new(videos: videos, params: params, user_id: current_user.id)
  end

  def show
    @youtube_video = YoutubeVideo.find(params[:id])
    @analysis_movie = @youtube_video.analysis_movie
    @analysis_presenter = MovieShowPresenter.new(@analysis_movie, user_id: current_user.id) if @analysis_movie
  end

  def fetch_subtitles
    @youtube_video = YoutubeVideo.find(params[:id])
    movie, result = analyze_video!(@youtube_video)
    redirect_to youtube_video_path(@youtube_video), notice: analysis_notice(result)
  rescue YoutubeVideoSubtitles::Error => error
    redirect_to youtube_video_path(@youtube_video), alert: error.message
  rescue StandardError => error
    log_analysis_error(error)
    redirect_to youtube_video_path(@youtube_video), alert: "Субтитри збережено, але не вдалося розібрати слова й леми. Спробуй ще раз."
  end

  def create
    attributes = YoutubeVideoMetadata.new(params[:url]).fetch
    @youtube_video = YoutubeVideo.find_or_initialize_by(video_id: attributes.fetch(:video_id))
    attributes[:description] ||= @youtube_video.description
    attributes[:user_id] = current_user.id unless @youtube_video.persisted?
    @youtube_video.assign_attributes(attributes)

    subtitles = @youtube_video.analysis_movie&.subtitles
    subtitles = YoutubeVideoSubtitles.new(@youtube_video.video_id).fetch if subtitles.blank?

    if @youtube_video.save
      movie, result = analyze_video!(@youtube_video, subtitles: subtitles)
      redirect_to youtube_video_path(@youtube_video), notice: analysis_notice(result)
    else
      redirect_to youtube_videos_path, alert: @youtube_video.errors.full_messages.to_sentence
    end
  rescue YoutubeVideoMetadata::InvalidUrl
    redirect_to youtube_videos_path, alert: "Введи посилання на відео YouTube."
  rescue YoutubeVideoMetadata::Unavailable => error
    redirect_to youtube_videos_path, alert: error.message
  rescue YoutubeVideoSubtitles::Error => error
    redirect_to youtube_videos_path, alert: "Відео не додано: #{error.message}"
  rescue StandardError => error
    log_analysis_error(error)
    if @youtube_video&.persisted?
      redirect_to youtube_video_path(@youtube_video), alert: "Відео збережено, але не вдалося завершити розбір слів і лем. Спробуй ще раз."
    else
      redirect_to youtube_videos_path, alert: "Відео не додано: не вдалося підготувати субтитри для розбору."
    end
  end

  private

  def analyze_video!(video, subtitles: nil)
    movie = video.analysis_movie
    if movie.nil? || movie.subtitles.blank?
      subtitles ||= YoutubeVideoSubtitles.new(video.video_id).fetch
      movie = video.create_analysis_movie!(subtitles)
    end

    current_digest = Digest::SHA256.hexdigest(movie.subtitles.to_s)
    return [ movie, nil ] if movie.lemma_analysis_digest == current_digest

    [ movie, MovieLemmaAnalyzer.new(movie).call ]
  end

  def analysis_notice(result)
    return "Слова й леми вже розібрані." unless result

    "Розбір завершено: #{result[:lemma_count]} лем і #{result[:analyzed_occurrences]} появ слів."
  end

  def log_analysis_error(error)
    Rails.logger.error("YouTube word and lemma analysis failed: #{error.class}: #{error.message}")
  end
end
