class YoutubeVideosController < ApplicationController
  def index
    videos = YoutubeVideo.includes(:analysis_movie).order(created_at: :desc).to_a
    @presenter = YoutubeVideosIndexPresenter.new(videos: videos)
  end

  def show
    @youtube_video = YoutubeVideo.find(params[:id])
    @analysis_movie = @youtube_video.analysis_movie
    @analysis_presenter = MovieShowPresenter.new(@analysis_movie) if @analysis_movie
  end

  def fetch_subtitles
    @youtube_video = YoutubeVideo.find(params[:id])
    subtitles = YoutubeVideoSubtitles.new(@youtube_video.video_id).fetch
    movie = @youtube_video.create_analysis_movie!(subtitles)
    redirect_to movie_path(movie.imdb_id), notice: "Субтитри отримано. Слова й леми готові до перегляду."
  rescue YoutubeVideoSubtitles::Error => error
    redirect_to youtube_video_path(@youtube_video), alert: error.message
  end

  def create
    attributes = YoutubeVideoMetadata.new(params[:url]).fetch
    @youtube_video = YoutubeVideo.find_or_initialize_by(video_id: attributes.fetch(:video_id))
    attributes[:description] ||= @youtube_video.description
    @youtube_video.assign_attributes(attributes)

    if @youtube_video.save
      redirect_to youtube_video_path(@youtube_video)
    else
      redirect_to youtube_videos_path, alert: @youtube_video.errors.full_messages.to_sentence
    end
  rescue YoutubeVideoMetadata::InvalidUrl
    redirect_to youtube_videos_path, alert: "Введи посилання на відео YouTube."
  rescue YoutubeVideoMetadata::Unavailable => error
    redirect_to youtube_videos_path, alert: error.message
  end

end
