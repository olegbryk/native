# AI Project Context

This document is a code-verified handoff for AI assistants and developers starting a new session. Update it when routes, external providers, quotas, tasks, or core data flows change. Verified against the repository on 2026-12-04; provider quotas can change, so follow the linked provider docs for current limits.

## What this app does

Native is a Rails app for studying English from movie and YouTube subtitles. Users sign in with Google, add movies or YouTube videos, see vocabulary extracted from English subtitles, and mark words or lemmas as `known`, `unknown`, or `learning`. Items with no user status are treated as `unseen`.

This is a server-rendered Rails app, not a standalone JSON API. Most routes return HTML or redirect. A few occurrence and status-update routes return JSON when the request asks for JSON; Stimulus controllers use those responses for inline updates.

## Stack and local setup

- Ruby 3.4.8 (`.ruby-version`), Rails 8.1.4.1, SQLite.
- Import maps, Turbo, Stimulus; CSS is in `app/assets/stylesheets/application.css`.
- Lemma analysis uses `engtagger` and `lemmatizer` Ruby gems.
- YouTube subtitles use Python `youtube-transcript-api==1.2.5` (`requirements.txt`).
- `bin/setup` prepares the app and Python environment. Start locally with `bin/rails server`.
- `config/boot.rb` automatically requires `config/local_env.rb` when present. That file is Git-ignored. Environment variables can also be supplied to the process/container.

Required/optional environment variables:

| Variable | Used for |
| --- | --- |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | Google OAuth login; without them, OAuth middleware is not configured. |
| `APP_URL` | Public app origin used for OAuth callback construction in production. |
| `TMDB_API_TOKEN` | TMDB Bearer token for movie search, details, descriptions, IDs, discovery, and posters. |
| `OMDB_API_KEY` | OMDb ratings and movie metadata; required for importing/search result details and random movie discovery. |
| `SUBDL_API_KEY` | SubDL subtitle search and download. |
| `YOUTUBE_TRANSCRIPT_PYTHON` | Optional Python executable override; Docker sets this to the app venv. Locally the service tries `.venv/bin/python`, then `python3`. |
| `RAILS_MASTER_KEY` | Production encrypted Rails credentials. |

Never commit API keys or `config/local_env.rb`. See `README.md` for Google OAuth setup and the deployment script. `bin/deploy` connects to the host configured in `NATIVE_SSH_TARGET`, pulls `main`, builds the image, and replaces the `native-app` container; production secrets and the SQLite DB are mounted from the server. After starting the container, it polls the Rails `/up` health endpoint and requires two successful checks 3 seconds apart. On failure it prints the last 100 container log lines and exits nonzero.

## Main code map

| Area | Files | Responsibility |
| --- | --- | --- |
| Routes | `config/routes.rb` | HTTP endpoints and resource actions. |
| Authentication | `app/controllers/application_controller.rb`, `sessions_controller.rb`, `app/models/user.rb`, `config/initializers/omniauth.rb` | Session-based auth; Google OAuth; authenticated-by-default controllers. |
| Movie pages and import | `app/controllers/movies_controller.rb`, `app/services/movie_title_search.rb`, `app/services/random_movie_queue_loader.rb`, `lib/random_movies.rb` | Movie list/search/import and random movie discovery. |
| Movie subtitles | `lib/subdl_subtitles.rb` | SubDL English SRT lookup and validated download. |
| YouTube | `app/controllers/youtube_videos_controller.rb`, `app/services/youtube_video_metadata.rb`, `app/services/youtube_video_subtitles.rb`, `script/fetch_youtube_transcript.py` | URL validation, metadata/description lookup, transcript fetch, SRT conversion. |
| Word indexing | `app/models/movie.rb`, `app/services/subtitle_word_parser.rb` | Subtitle save hook that rebuilds normalized word frequency records. |
| Lemmas | `app/services/movie_lemma_analyzer.rb`, `app/models/word_lemma.rb`, `app/models/movie_lemma_word.rb` | Local POS tagging/lemmatization and per-movie lemma/form frequencies. |
| User progress | `app/services/user_lemma_status_sync.rb`, `app/controllers/movie_words_controller.rb`, `movie_lemmas_controller.rb`, `profiles_controller.rb` | Status writes and synchronization between related words and lemmas. |
| Query/view data | `app/presenters/`, `app/views/` | Batch counts, sorting, pagination, and HTML rendering. |
| Browser behavior | `app/javascript/controllers/` | Inline vocabulary status changes, keyboard shortcuts, and lazy occurrence examples. |
| Manual operations | `lib/tasks/*.rake` | Rake tasks listed below. |
| DB | `db/schema.rb`, `db/migrate/` | Main application schema and migrations. Solid Queue has a separate `db/queue_schema.rb`. |

## Data model and core flows

- `movies` is the central subtitle/analysis record. A real film is unique by IMDb ID; a YouTube video gets a linked analysis movie with IMDb ID `youtube_<video_id>`. Movies require a user owner.
- `youtube_videos` stores unique YouTube ID, canonical URL, title, thumbnail, description, and owner. `movies.youtube_video_id` links its analysis movie.
- `movie_queue_entries` are ordered queue placements. Higher `priority` batches show first; `position` orders within a batch. Movies can have more than one queue entry, while the movie row is unique.
- `words` stores normalized word forms globally. `movie_words` stores each movie's frequency for a word.
- `lemmas` stores lemma text globally. `word_lemmas` maps normalized word forms to one or more lemmas/POS. `movie_lemma_words` stores per-movie form-to-lemma counts.
- `user_words` and `user_lemmas` store per-user statuses. Missing rows count as `unseen`; stored status options are `known`, `unknown`, and `learning` (the DB enum also recognizes `unseen`).
- `user_movie_activities` records last study time per user/movie.

Movie subtitle flow: `Movie#sync_words!` runs after subtitle changes, parses SRT text, normalizes case/apostrophes, and replaces that movie's word-frequency rows. Lemma analysis is a separate local operation; it stores a SHA-256 digest of the subtitle text in `movies.lemma_analysis_digest`. Presenters consider lemma data current only when that digest matches current subtitles.

YouTube add flow: validate URL and extract 11-character video ID → get title/thumbnail from YouTube oEmbed → scrape the watch page for `shortDescription` (meta description is a fallback) → fetch English captions through the Python library unless a stored analysis movie already has subtitles → save video and linked movie → index words → analyze lemmas if the stored digest is stale.

`UserLemmaStatusSync.update_word!` writes the word status and copies it to all linked lemmas. `update_lemma!` writes the lemma status and copies it to all mapped word forms. This is intentional synchronization, so changing one lemma/form can update several related entries for that user.

## HTTP endpoints

All routes below require a logged-in user unless marked **public**. Authentication is enforced in `ApplicationController`; Google OAuth entry/callback routes are the exception.

| Method | Path | Action / purpose |
| --- | --- | --- |
| `GET` | `/up` | Rails health check. **Public.** |
| `GET` | `/login` | Login screen. **Public.** |
| `GET` / `POST` | `/auth/failure` | OmniAuth failure callback. **Public.** |
| `GET` | `/auth/:provider/callback` | OAuth callback; configured provider is `google_oauth2`. **Public.** |
| `DELETE` | `/logout` | Clear session and redirect to login. |
| `GET` | `/` | Movie queue/list. Query params include `sort`, `page`. |
| `GET` | `/movies/search?query=...` | TMDB title search; annotates matching local movies. |
| `POST` | `/movies/import_search_result` | Import TMDB result by `tmdb_id`; validates English movie via TMDB/OMDb, then fetches English subtitles from SubDL. |
| `GET` | `/movies/:id` | Movie detail; fetches SubDL subtitles only when no subtitles are saved. `:id` is IMDb ID. |
| `GET` | `/movies/:id/vocabulary?status=...` | Movie word list filtered by status. |
| `GET` | `/movies/:id/lemmas?status=...` | Movie lemma list filtered by status. |
| `POST` | `/movies/:id/analyze_lemmas` | Run local lemma analysis for saved subtitles. |
| `GET` | `/movies/:movie_id/vocabulary/:word_id/occurrences` | JSON with up to 3 subtitle examples for a word. |
| `PATCH` | `/movies/:movie_id/vocabulary/:word_id` | Set word status; HTML redirects or JSON returns updated counts. |
| `GET` | `/movies/:movie_id/lemmas/:lemma_id/occurrences` | JSON with lemma forms and up to 3 matching subtitle examples. |
| `PATCH` | `/movies/:movie_id/lemmas/:lemma_id` | Set lemma status; HTML redirects or JSON returns updated counts. |
| `GET` | `/youtube_videos` | Current user's YouTube list; query params include `sort`, `query`, `page`. |
| `POST` | `/youtube_videos` | Add video by submitted URL; metadata/transcript work is synchronous in the request. |
| `GET` | `/youtube_videos/:id` | Video detail/player and linked analysis progress. |
| `POST` | `/youtube_videos/:id/fetch_subtitles` | Fetch/retry English transcript and analyze the linked movie. |
| `GET` | `/profile` | User's word/lemma lists; query params `list`, `status`, `page`. |
| `PATCH` | `/profile/words/:word_id` | Update a word status in the profile. |
| `PATCH` | `/profile/lemmas/:lemma_id` | Update a lemma status in the profile. |
| `GET` | `/about` | About/help page. |

There is no general `/api/*` namespace. Word/lemma occurrence endpoints always render JSON. Status PATCH endpoints render JSON only when the request uses JSON format/Accept; otherwise they redirect back to the selected list. Status values accepted for updates are `known`, `unknown`, `learning` (unseen is represented by no saved user row for normal flows).

## External API quotas and reset behavior

Most entries below are provider limits with no app-side counters. The daily random movie importer has an app-level ceiling based on movies created during the UTC date; it is a conservative proxy, not an exact provider usage counter. Check provider account dashboards/response headers before other bulk imports.

| Provider / code use | Current limit or behavior | Reset / recovery |
| --- | --- | --- |
| TMDB v3 (`lib/random_movies.rb`, `app/services/movie_title_search.rb`) | Legacy `40/10 sec` limit was disabled. TMDB says current upper limits are roughly in the `40 requests/sec` range and can change; respect HTTP `429`. | No exact reset window is promised in current docs. Back off on `429`; do not assume midnight reset. [TMDB rate limit docs](https://developer.themoviedb.org/docs/rate-limiting), [TMDB errors](https://developer.themoviedb.org/docs/errors). |
| OMDb (`lib/random_movies.rb`, `app/services/movie_title_search.rb`) | Free API key: `1,000` daily requests. | The official key page says daily limit but does not state reset timezone/time. Treat exact reset time as unspecified; check key/account/provider response. [OMDb API key page](https://www.omdbapi.com/apikey.aspx?at=freeAcct). |
| SubDL (`lib/subdl_subtitles.rb`) | Provider free tier: `2,000` API requests/searches and `50` subtitle downloads per day. The daily importer reserves five and computes its maximum from today's movie creation count (`50 - 5 - imported today`). | Provider counters reset at `00:00 UTC`. The recurring import runs daily at `23:55 UTC`, five minutes before reset, and checks the UTC day immediately before each subtitle file download. Provider usage endpoint/headers are not currently queried. [SubDL developer docs](https://subdl.com/developers), [SubDL daily reset details](https://subdl.com/el/plugins/kodi). |
| YouTube captions (`youtube-transcript-api`, `script/fetch_youtube_transcript.py`) | This is an unofficial library that calls YouTube directly, not YouTube Data API. YouTube may block an IP after traffic or based on IP reputation; there is no reliable published numeric quota. App timeout is 45 seconds per fetch; app maps `RequestBlocked`/`IpBlocked` to a temporary rate-limit message. | No fixed cooldown/reset time is documented; wait and retry later. Library maintainers explicitly say block duration/threshold is inconsistent. [Library README: IP blocks](https://github.com/jdepoix/youtube-transcript-api#working-around-ip-bans-requestblocked-or-ipblocked-exception), [maintainer discussion](https://github.com/jdepoix/youtube-transcript-api/issues/303). |
| YouTube metadata (`app/services/youtube_video_metadata.rb`) | Uses YouTube oEmbed for title/thumbnail and an ordinary watch-page HTML request for description; no YouTube Data API key or app-side rate counter. | No quota/reset window is configured by this app. Network failures return metadata without a description where possible. |
| Google OAuth | Used only for sign-in. No app-side quota management or reset behavior. | Google controls OAuth limits; no application quota/reset value is configured here. |

Provider quota numbers may change. Re-check provider docs at the time of any bulk operation. SubDL `/api/v2/me` is the useful live-usage check; there is no equivalent built into the app for TMDB/OMDb/YouTube.

## Where external calls happen / usage hotspots

- Movie search: one TMDB search request; matching local results can cause additional TMDB external-ID lookups to distinguish same-title/same-year films.
- Import a search result: TMDB details + external IDs, one OMDb lookup, then SubDL search + subtitle download.
- Open a movie: SubDL is called only if the local movie has no saved subtitles. Once saved, normal visits are local DB reads.
- Random discovery: `RandomMovies.fetch` samples up to 10 TMDB discovery pages, then checks candidate IMDb IDs and ratings via TMDB/OMDb until it finds the requested count. `RandomMovieQueueLoader` can repeat batches and also checks SubDL for unseen movies. This is the highest-risk action for consuming external quota; avoid repeated bulk runs when keys are near their limits.
- Missing movie descriptions task: one TMDB find call per movie with no description.
- Add YouTube: one oEmbed call + one watch-page fetch for description, then one transcript fetch when no saved subtitles exist. Existing saved transcript is reused.
- Lemma analysis and vocabulary status changes are local CPU/SQLite work; they do not call external APIs.

## Rake tasks and recurring work

| Task | Source | Purpose |
| --- | --- | --- |
| `movies:load_random` | `lib/tasks/movies.rake` | Fill the next batch of random English films with subtitles. **Current mismatch:** the task calls `RandomMovieQueueLoader.new.call` with no args, but `RandomMovieQueueLoader#call` currently requires `user_id:`. As checked, this task will raise an argument error until the caller is fixed. |
| `movies:fetch_descriptions` | `lib/tasks/movies.rake` | Fetch TMDB English overview for movies whose `description` is blank. |
| `DailyRandomMovieImportJob` | `app/jobs/daily_random_movie_import_job.rb`, configured in `config/recurring.yml` | At 23:55 UTC, sequentially imports eligible random English movies for user ID 1, up to the daily budget (`50 - 5 reserved - movies imported today`), and runs word/lemma analysis immediately after each movie is saved. Start, finish, and failure events are written to production Rails logs (STDOUT). The loader is `app/services/daily_random_movie_loader.rb`. |
| `youtube:refresh_descriptions` | `lib/tasks/youtube.rake` | Fetch metadata description for YouTube records whose description is blank. |
| `movie_lemmas:analyze_all` | `lib/tasks/movie_lemmas.rake` | Re-run local lemma analysis for all movies with subtitles. |
| `movie_lemmas:analyze_missing` | `lib/tasks/movie_lemmas.rake` | Re-analyze only movies where the subtitle SHA-256 digest is missing or stale. |

Solid Queue is configured and production runs its supervisor inside Puma via `SOLID_QUEUE_IN_PUMA=true` in `bin/deploy`. The production queue database pool is explicitly 5 connections; this must remain at least two greater than the largest configured worker thread count (currently 3), or Solid Queue exits and Puma shuts down. `config/recurring.yml` clears finished jobs hourly and runs the daily random movie importer at 23:55 UTC. The importer runs word parsing from the Movie subtitle save callback, then lemma analysis synchronously before moving to the next film. Production logs go to STDOUT; search the `native-app` container logs for `[DailyRandomMovieImportJob]` to see whether it started, finished, or failed.

`bin/deploy` installs a host cron schedule in `/etc/cron.d/native-db-backups`: daily at 02:30 and weekly Sunday at 02:45 server-local time. `bin/backup-production-db daily` makes a live-safe snapshot of the primary production SQLite DB via SQLite `.backup`, checks `PRAGMA integrity_check`, then uploads to `gdrive:Native Backups/native-daily.sqlite3`. The weekly command promotes that latest daily snapshot into the weekly slot; after four successful weekly rotations, the next weekly run first promotes the previous weekly slot to monthly, then updates weekly from daily. This yields three rotating Drive slots and does not make a separate calendar-month snapshot. Install and authorize `rclone` as the deployment account on the server before uploads can succeed. Log file: `storage/backups/backup.log`. Cache, queue, and cable databases are excluded as transient.

## Known implementation details / cautions

- `README.md` contains older instructions describing “Інші фільми”/`RandomMovies.fetch`; current UI offers title search and manual import. Prefer code and this context document over stale UI workflow text in README.
- `movies:load_random` has the required-argument mismatch called out above.
- The movie index presenter paginates 50 records; YouTube index also paginates 50. Profile lists paginate 500.
- Lemma analysis is synchronous on the movie analyze action and YouTube create/retry path; large subtitles can make requests slow. There is no custom background job for it.
- Movie and YouTube cards share `app/views/shared/_media_card.html.erb`; styles are shared and selectively scoped with classes such as `.movie-listing-card` and `.youtube-media-card`.
- Vocabulary JS behavior lives in Stimulus controllers; keep server-rendered forms functional because non-JS requests still redirect.
- SubDL automatic import capacity is estimated from `Movie.created_at` for the current UTC day (`50` daily limit minus a `5` manual reserve); it is not a provider-side quota counter and won't include subtitle downloads for existing movies. The importer runs at 23:55 UTC, five minutes before the provider's daily reset.

## Tests

Tests live under `test/` (Rails Minitest): controller tests, movie/subtitle parser model tests, and service tests for random movie selection/SubDL. Use the relevant narrow test before the full suite when a code change requires verification.
