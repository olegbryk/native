require "json"
require "net/http"
require "uri"

class RandomMovies
  class ApiError < StandardError; end

  def self.fetch(count: 10, allow_partial: false)
    new.fetch(count: count, allow_partial: allow_partial)
  end

  def initialize(tmdb_token: ENV["TMDB_API_TOKEN"], omdb_key: ENV["OMDB_API_KEY"], random: Random.new)
    @tmdb_token = tmdb_token
    @omdb_key = omdb_key
    @random = random
  end

  def fetch(count: 10, allow_partial: false)
    raise ArgumentError, "count must be positive" unless count.positive?
    raise ApiError, "Set TMDB_API_TOKEN and OMDB_API_KEY" if @tmdb_token.to_s.empty? || @omdb_key.to_s.empty?

    first_page = discover(1)
    total_pages = [ first_page.fetch("total_pages"), 500 ].min
    raise ApiError, "TMDB returned no English movies" if total_pages.zero?

    pages = (1..total_pages).to_a.shuffle(random: @random).first(10)
    movies = []
    seen_ids = {}

    pages.each do |page|
      results = (page == 1 ? first_page : discover(page)).fetch("results").shuffle(random: @random)

      results.each do |candidate|
        next unless candidate["original_language"] == "en"

        external_ids = tmdb_get("/movie/#{candidate.fetch('id')}/external_ids")
        imdb_id = external_ids["imdb_id"]
        next if imdb_id.to_s.empty? || seen_ids[imdb_id]

        seen_ids[imdb_id] = true
        movie = omdb_get(imdb_id)
        next unless movie["Response"] == "True" && movie["Type"] == "movie"
        next unless movie["Language"].to_s.split(", ").include?("English")

        rating = Float(movie["imdbRating"], exception: false)
        next unless rating && rating >= 7
        year = movie["Year"].to_s[/\A\d{4}/].to_i
        next unless year > 1980

        movies << movie_data(movie, imdb_id).merge(description: candidate["overview"].to_s.strip.presence, poster_path: candidate["poster_path"])
        return movies if movies.size == count
      end
    end

    return movies if allow_partial

    raise ApiError, "Found only #{movies.size} matching movies after checking 10 TMDB pages"
  end

  private

  def movie_data(movie, imdb_id)
    {
      title: movie.fetch("Title"),
      year: movie.fetch("Year"),
      imdb_rating: Float(movie["imdbRating"], exception: false),
      imdb_id: imdb_id
    }
  end

  def discover(page)
    tmdb_get("/discover/movie", with_original_language: "en", "vote_average.gte": 7,
      "primary_release_date.gte": "1981-01-01",
      include_adult: "false", include_video: "false", page: page)
  end

  def tmdb_get(path, params = {})
    uri = URI("https://api.themoviedb.org/3#{path}")
    uri.query = URI.encode_www_form(params)
    get_json(uri, "Authorization" => "Bearer #{@tmdb_token}")
  end

  def omdb_get(imdb_id)
    uri = URI("https://www.omdbapi.com/")
    uri.query = URI.encode_www_form(i: imdb_id, apikey: @omdb_key)
    get_json(uri)
  end

  def get_json(uri, headers = {})
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
      http.get(uri.request_uri, headers)
    end
    log_api_response(uri, response)
    raise ApiError, "#{uri.host} returned HTTP #{response.code}: #{safe_body(response.body).truncate(500)}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  rescue JSON::ParserError => error
    raise ApiError, "Invalid JSON from #{uri.host}: #{error.message}"
  rescue SocketError, SystemCallError, Timeout::Error => error
    raise ApiError, "Could not reach #{uri.host}: #{error.class}"
  end

  def log_api_response(uri, response)
    Rails.logger.info("External API #{uri.host}#{uri.path} status=#{response.code} body=#{safe_body(response.body).truncate(1200).inspect}")
  end

  def safe_body(body)
    body.to_s
      .gsub(/([?&]api_key=)[^&"\s]+/i, "\\1[REDACTED]")
      .gsub(/([\"']?(?:api_key|apikey)[\"']?\s*:\s*[\"'])[^\"']+/i, "\\1[REDACTED]")
  end
end
