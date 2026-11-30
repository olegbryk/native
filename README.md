# English Through Movies

Ruby 3.4.8 and Rails 8.1.4.1.

Run `bin/setup` to install dependencies and prepare the database, then
`bin/rails server` to start the app.

Open `http://127.0.0.1:3000/` to see 10 movies. Select a title to open its
page; the URL contains its IMDb ID. "Інші фільми" loads a new random list.

## Random movies in Rails console

Set `TMDB_API_TOKEN` to your TMDB API Read Access Token and `OMDB_API_KEY` to
your OMDb API key. For local development, put them in `config/local_env.rb`:

```ruby
ENV["TMDB_API_TOKEN"] ||= "your TMDB API Read Access Token"
ENV["OMDB_API_KEY"] ||= "your OMDb API key"
```

Rails loads this local file at boot; Git ignores it. You can also set the
variables in your shell environment instead. Keep credentials out of Git.

Run `bin/rails console`, then:

```ruby
RandomMovies.fetch
```

This returns 10 random English-language movies with IMDb rating strictly
greater than 7. Each item has `title`, `year`, `imdb_rating`, and `imdb_id`.
TMDB supplies candidate movies and IMDb IDs; OMDb supplies the IMDb rating.
TMDB rating 7 or higher is used only to narrow the candidate pool; every
returned movie is checked against its IMDb rating from OMDb.
The selection samples up to 10 random TMDB discovery pages (up to page 500),
so it is not a uniform sample of every movie. It raises an error if the sample
does not contain 10 matches. The current filters may include short or silent
films. Loading a new list makes live API requests and may take several seconds.
