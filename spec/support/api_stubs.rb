# frozen_string_literal: true

module ApiStubs
  class RandomMoviesClient < ::RandomMovies
    def initialize(movies)
      super(tmdb_token: "test", omdb_key: "test", random: Random.new(1))
      @movies = movies
    end

    private

    def get_json(uri, _headers = {})
      params = URI.decode_www_form(uri.query.to_s).to_h
      case uri.path
      when "/3/discover/movie"
        {
          "total_pages" => 1,
          "results" => @movies.keys.map { |id| { "id" => id, "original_language" => "en" } }
        }
      when %r{\A/3/movie/(\d+)/external_ids\z}
        { "imdb_id" => "tt#{Regexp.last_match(1)}" }
      when "/"
        @movies.fetch(params.fetch("i").delete_prefix("tt").to_i)
      end
    end
  end

  class SubdlClient < ::SubdlSubtitles
    attr_reader :requests

    def initialize(search:, download: nil)
      super(api_key: "test")
      @search = search
      @download = download
      @requests = []
    end

    private

    def get(uri, _redirects_left = 2)
      @requests << uri
      uri.path.end_with?("/search") ? @search.to_json : @download
    end
  end

  def self.subtitle(id, language, format, url: "/subtitle/#{id}/file123")
    {
      "n_id" => id,
      "unpack_files" => [ { "language" => language, "format" => format, "url" => url } ]
    }
  end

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
