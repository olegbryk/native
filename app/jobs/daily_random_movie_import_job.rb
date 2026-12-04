class DailyRandomMovieImportJob < ApplicationJob
  queue_as :background

  def perform
    result = DailyRandomMovieLoader.new.call
    Rails.logger.info("Daily random movie import finished: added=#{result.added_count}, error=#{result.error.inspect}")
  end
end
