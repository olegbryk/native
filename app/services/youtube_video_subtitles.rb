require "json"
require "open3"
require "timeout"

class YoutubeVideoSubtitles
  class Error < StandardError; end
  class NotAvailable < Error; end
  class Unavailable < Error; end

  SCRIPT_PATH = Rails.root.join("script", "fetch_youtube_transcript.py").freeze
  VIDEO_ID_FORMAT = /\A[A-Za-z0-9_-]{11}\z/

  def initialize(video_id)
    @video_id = video_id.to_s
  end

  def fetch
    raise NotAvailable, "Некоректне посилання на відео YouTube." unless @video_id.match?(VIDEO_ID_FORMAT)

    stdout, stderr, status = Timeout.timeout(45) do
      Open3.capture3(python_executable, SCRIPT_PATH.to_s, @video_id)
    end
    return to_srt(JSON.parse(stdout)) if status.success?

    handle_library_error(stderr)
  rescue Timeout::Error
    raise Unavailable, "YouTube не відповів вчасно. Спробуй ще раз пізніше."
  rescue Errno::ENOENT => error
    raise Unavailable, "Не знайдено Python або youtube-transcript-api. Виконай інструкції з README. (#{error.message})"
  rescue JSON::ParserError => error
    raise Unavailable, "youtube-transcript-api повернув неочікувану відповідь: #{error.message}"
  end

  private

  def python_executable
    ENV["YOUTUBE_TRANSCRIPT_PYTHON"].presence || begin
      local_python = Rails.root.join(".venv", "bin", "python")
      local_python.file? ? local_python.to_s : "python3"
    end
  end

  def handle_library_error(stderr)
    details = JSON.parse(stderr)
    case details["error"]
    when "NoTranscriptFound", "TranscriptsDisabled"
      raise NotAvailable, "Для цього відео не знайдено доступних англійських субтитрів."
    when "VideoUnavailable", "VideoUnplayable"
      raise NotAvailable, "Відео недоступне для отримання субтитрів."
    when "RequestBlocked", "IpBlocked"
      raise Unavailable, "YouTube тимчасово обмежив запити з цієї IP-адреси. Спробуй пізніше."
    else
      raise Unavailable, "Не вдалося отримати субтитри: #{details["message"].presence || details["error"]}"
    end
  rescue JSON::ParserError
    raise Unavailable, "Не вдалося отримати субтитри: #{stderr.presence || "помилка youtube-transcript-api"}"
  end

  def to_srt(payload)
    cues = payload.fetch("snippets").filter_map do |snippet|
      text = snippet.fetch("text").to_s.gsub(/\s+/, " ").strip
      next if text.blank?

      start_ms = (snippet.fetch("start").to_f * 1_000).round
      end_ms = start_ms + (snippet.fetch("duration").to_f * 1_000).round
      [ start_ms, end_ms, text ]
    end
    raise NotAvailable, "Англійська доріжка субтитрів порожня." if cues.empty?

    cues.each_with_index.map do |(start_ms, end_ms, text), index|
      "#{index + 1}\n#{timestamp(start_ms)} --> #{timestamp(end_ms)}\n#{text}"
    end.join("\n\n")
  rescue KeyError => error
    raise Unavailable, "Неповна відповідь youtube-transcript-api: #{error.message}"
  end

  def timestamp(milliseconds)
    hours, remainder = milliseconds.divmod(3_600_000)
    minutes, remainder = remainder.divmod(60_000)
    seconds, millis = remainder.divmod(1_000)
    format("%02d:%02d:%02d,%03d", hours, minutes, seconds, millis)
  end
end
