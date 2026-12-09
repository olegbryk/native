require "digest"

class YoutubeVideosController < ApplicationController
  skip_before_action :authenticate_user!, only: %i[index show]

  def index
    videos = YoutubeVideo.includes(:analysis_movie).order(created_at: :desc).to_a
    @presenter = YoutubeVideosIndexPresenter.new(videos: videos, params: params, user_id: current_user&.id)
  end

  def show
    @youtube_video = YoutubeVideo.find(params[:id])
    @analysis_movie = @youtube_video.analysis_movie
    if current_user && @analysis_movie&.movie_words&.exists?
      return redirect_to vocabulary_movie_path(@analysis_movie.imdb_id), status: :moved_permanently
    end

    @analysis_presenter = MovieShowPresenter.new(@analysis_movie, user_id: current_user.id) if current_user && @analysis_movie
    if @analysis_presenter && @analysis_movie.subtitles.present?
      @idiom_presenter = MovieIdiomsPresenter.new(
        movie: @analysis_movie,
        user_id: current_user.id,
        requested_status: VocabularyStatus::DEFAULT
      )
    end
  end

  def fetch_subtitles
    @youtube_video = YoutubeVideo.find(params[:id])
    analyze_video!(@youtube_video)
    redirect_to youtube_video_path(@youtube_video)
  rescue YoutubeVideoSubtitles::Error => error
    redirect_to youtube_video_path(@youtube_video), alert: error.message
  rescue StandardError => error
    log_analysis_error(error)
    redirect_to youtube_video_path(@youtube_video), alert: "Subtitles were saved, but words and lemmas couldn't be analyzed. Please try again."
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
      analyze_video!(@youtube_video, subtitles: subtitles)
      redirect_to youtube_video_path(@youtube_video)
    else
      redirect_to youtube_videos_path, alert: @youtube_video.errors.full_messages.to_sentence
    end
  rescue YoutubeVideoMetadata::InvalidUrl
    redirect_to youtube_videos_path, alert: "Enter a YouTube video URL."
  rescue YoutubeVideoMetadata::Unavailable => error
    redirect_to youtube_videos_path, alert: error.message
  rescue YoutubeVideoSubtitles::Error => error
    redirect_to youtube_videos_path, alert: "Video wasn't added: #{error.message}"
  rescue StandardError => error
    log_analysis_error(error)
    if @youtube_video&.persisted?
      redirect_to youtube_video_path(@youtube_video), alert: "Video was saved, but word and lemma analysis couldn't be completed. Please try again."
    else
      redirect_to youtube_videos_path, alert: "Video wasn't added: subtitles couldn't be prepared for analysis."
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

  def log_analysis_error(error)
    Rails.logger.error("YouTube word and lemma analysis failed: #{error.class}: #{error.message}")
  end
end
