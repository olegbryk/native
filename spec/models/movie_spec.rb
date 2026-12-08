# frozen_string_literal: true

require "rails_helper"
require "stringio"

RSpec.describe Movie do
  it "does not write subtitle text to SQL logs when saving" do
    output = StringIO.new
    original_logger = ActiveRecord::Base.logger
    ActiveRecord::Base.logger = ActiveSupport::Logger.new(output)
    first_srt = "1\n00:00:01,000 --> 00:00:02,000\nPrivate first line"
    second_srt = "1\n00:00:01,000 --> 00:00:02,000\nPrivate second line"

    user = User.create!(name: "Test")
    movie = described_class.create!(imdb_id: "tt1234567", title: "Example", year: "2022", imdb_rating: 8.2,
      subtitles: first_srt, user: user)
    movie.update!(subtitles: second_srt)
    described_class.count

    aggregate_failures do
      expect(output.string).to include("SELECT COUNT(*)")
      expect(output.string).not_to include("Private first line")
      expect(output.string).not_to include("Private second line")
    end
  ensure
    ActiveRecord::Base.logger = original_logger
  end
end
