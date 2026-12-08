# frozen_string_literal: true

module ApiStubs
  def with_movie_results(results)
    results = results.dup
    allow(RandomMovies).to receive(:fetch) do |*|
      result = results.shift || raise("Unexpected API call")
      raise result if result.is_a?(Exception)

      result
    end
    yield
  end

  def with_subtitle_results(results)
    results = results.dup
    allow(SubdlSubtitles).to receive(:fetch) do |*|
      raise "Unexpected subtitle API call" if results.empty?

      result = results.shift
      raise result if result.is_a?(Exception)

      result
    end
    yield
  end
end

RSpec.configure do |config|
  config.include ApiStubs, type: :request
end
