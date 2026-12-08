# frozen_string_literal: true

require "rails_helper"
require "stringio"

RSpec.describe Movie do
  let(:output) { StringIO.new }
  let(:original_logger) { ActiveRecord::Base.logger }
  let(:first_srt) { "1\n00:00:01,000 --> 00:00:02,000\nPrivate first line" }
  let(:second_srt) { "1\n00:00:01,000 --> 00:00:02,000\nPrivate second line" }
  let(:movie) do
    described_class.create!(imdb_id: "tt1234567", title: "Example", year: "2022", imdb_rating: 8.2,
      subtitles: first_srt, user: User.create!(name: "Test"))
  end

  before { ActiveRecord::Base.logger = ActiveSupport::Logger.new(output) }
  after { ActiveRecord::Base.logger = original_logger }

  it "does not write subtitle text to SQL logs when saving" do
    movie
    movie.update!(subtitles: second_srt)
    described_class.count

    aggregate_failures do
      expect(output.string).to include("SELECT COUNT(*)")
      expect(output.string).not_to include("Private first line")
      expect(output.string).not_to include("Private second line")
    end
  end
end
