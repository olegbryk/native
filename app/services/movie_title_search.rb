require "json"
require "net/http"
require "uri"

class MovieTitleSearch
  class ApiError < StandardError; end

  def initialize(tmdb_token: ENV["TMDB_API_TOKEN"], omdb_key: ENV["OMDB_API_KEY"])
    @tmdb_token = tmdb_token
    @omdb_key = omdb_key
  end

  def search(query)
    raise ApiError, "Set TMDB_API_TOKEN" if @tmdb_token.to_s.empty?

    response = tmdb_get("/search/movie", query: query, include_adult: "false", language: "en-US", page: 1)
    Array(response["results"]).select { |movie| movie["original_language"] == "en" }.first(20).map do |movie|
      {
        tmdb_id: movie.fetch("id"),
        title: movie["title"].presence || movie["original_title"],
        year: movie["release_date"].to_s[/\A\d{4}/],
        overview: movie["overview"],
        rating: movie["vote_average"],
        poster_path: movie["poster_path"]
      }
    end
  end

  def imdb_id_for(tmdb_id)
    tmdb_get("/movie/#{Integer(tmdb_id)}/external_ids")["imdb_id"]
  rescue ArgumentError, TypeError
    raise ApiError, "Invalid movie identifier."
  end

  def description_for_imdb(imdb_id)
    raise ApiError, "Set TMDB_API_TOKEN" if @tmdb_token.to_s.empty?

    result = tmdb_get("/find/#{URI.encode_www_form_component(imdb_id)}",
      external_source: "imdb_id", language: "en-US")
    movie = Array(result["movie_results"]).find { |candidate| candidate["original_language"] == "en" }
    movie&.dig("overview").to_s.strip.presence
  end

  def poster_path_for_imdb(imdb_id)
    raise ApiError, "Set TMDB_API_TOKEN" if @tmdb_token.to_s.empty?

    result = tmdb_get("/find/#{URI.encode_www_form_component(imdb_id)}", external_source: "imdb_id", language: "en-US")
    movie = Array(result["movie_results"]).find { |candidate| candidate["original_language"] == "en" }
    movie&.dig("poster_path").to_s.presence
  end

  def movie_data(tmdb_id)
    raise ApiError, "Set TMDB_API_TOKEN and OMDB_API_KEY" if @tmdb_token.to_s.empty? || @omdb_key.to_s.empty?

    details = tmdb_get("/movie/#{Integer(tmdb_id)}")
    raise ApiError, "This movie isn't in English." unless details["original_language"] == "en"

    external_ids = tmdb_get("/movie/#{Integer(tmdb_id)}/external_ids")
    imdb_id = external_ids["imdb_id"].to_s
    raise ApiError, "No IMDb ID was found for this movie." if imdb_id.empty?

    movie = omdb_get(imdb_id)
    raise ApiError, "OMDb couldn't find this movie." unless movie["Response"] == "True" && movie["Type"] == "movie"
    unless movie["Language"].to_s.split(",").map(&:strip).include?("English")
      raise ApiError, "OMDb doesn't list English as this movie's language."
    end

    rating = Float(movie["imdbRating"], exception: false)
    year = movie["Year"].to_s[/\A\d{4}/] || details["release_date"].to_s[/\A\d{4}/]
    raise ApiError, "This movie has no IMDb rating." unless rating
    raise ApiError, "Couldn't determine the movie's release year." unless year

    {
      imdb_id: imdb_id,
      title: movie.fetch("Title"),
      year: year,
      imdb_rating: rating,
      description: details["overview"].to_s.strip.presence,
      poster_path: details["poster_path"]
    }
  rescue ArgumentError, TypeError
    raise ApiError, "Invalid movie identifier."
  end

  private

  def tmdb_get(path, params = {})
    uri = URI("https://api.themoviedb.org/3#{path}")
    uri.query = URI.encode_www_form(params) if params.any?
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
    Rails.logger.info("External API #{uri.host}#{uri.path} status=#{response.code} body=#{response.body.to_s.truncate(1200).inspect}")
    raise ApiError, "#{uri.host} returned HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  rescue JSON::ParserError => error
    raise ApiError, "Invalid JSON from #{uri.host}: #{error.message}"
  rescue SocketError, SystemCallError, Timeout::Error => error
    raise ApiError, "Could not reach #{uri.host}: #{error.class}"
  end
end
