class DailyRandomMovieImportJob < ApplicationJob
  queue_as :background

  def perform
    started_at = Time.current
    Rails.logger.info("[DailyRandomMovieImportJob] started at=#{started_at.iso8601} timezone=#{Time.zone.name} user_id=#{DailyRandomMovieLoader::OWNER_USER_ID} daily_limit=#{DailyRandomMovieLoader::DAILY_SUBTITLE_DOWNLOAD_LIMIT} reserve=#{DailyRandomMovieLoader::MANUAL_DOWNLOAD_RESERVE}")

    result = DailyRandomMovieLoader.new.call
    Rails.logger.info("[DailyRandomMovieImportJob] finished at=#{Time.current.iso8601} duration_seconds=#{(Time.current - started_at).round(2)} added=#{result.added_count} error=#{result.error.inspect}")
  rescue StandardError => error
    Rails.logger.error("[DailyRandomMovieImportJob] failed at=#{Time.current.iso8601} error=#{error.class}: #{error.message}")
    raise
  end
end
