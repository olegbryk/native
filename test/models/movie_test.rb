require "test_helper"
require "stringio"

class MovieTest < ActiveSupport::TestCase
  test "saving subtitles does not write their text to SQL logs" do
    output = StringIO.new
    original_logger = ActiveRecord::Base.logger
    ActiveRecord::Base.logger = ActiveSupport::Logger.new(output)
    first_srt = "1\n00:00:01,000 --> 00:00:02,000\nPrivate first line"
    second_srt = "1\n00:00:01,000 --> 00:00:02,000\nPrivate second line"

    movie = Movie.create!(imdb_id: "tt1234567", title: "Example", year: "2022", imdb_rating: 8.2, subtitles: first_srt)
    movie.update!(subtitles: second_srt)
    Movie.count

    assert_includes output.string, "SELECT COUNT(*)"
    assert_not_includes output.string, "Private first line"
    assert_not_includes output.string, "Private second line"
  ensure
    ActiveRecord::Base.logger = original_logger
  end
end
