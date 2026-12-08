# English Through Movies

For an AI/developer handoff with architecture, routes, tasks, external API quotas, and reset behavior, see [AI_CONTEXT.md](AI_CONTEXT.md).

Ruby 3.4.8 and Rails 8.1.4.1.

Run `bin/setup` to install dependencies and prepare the database, then
`bin/rails server` to start the app.

## Google sign-in

The app requires Google sign-in. Create an OAuth client in Google Cloud Console
with application type **Web application**, then add these authorized redirect
URIs:

- Local: `http://localhost:3000/auth/google_oauth2/callback`
- Production: `https://YOUR_APP_HOST/auth/google_oauth2/callback`

Set `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` in the Rails process
environment. Set `APP_URL` to the public app origin in production (for example,
`https://native.example.com`) so OmniAuth can build the correct callback URL.
Keep the client secret out of source control. After configuration, visit
`/login` and choose **Увійти через Google**.

The first Google account to sign in is linked to the existing user with ID 1,
so the current dictionary progress remains intact. Further Google accounts get
their own word and lemma progress.

YouTube subtitle retrieval uses `youtube-transcript-api`. `bin/setup` creates a
local Python virtual environment and installs this dependency. To install it
manually instead:

```sh
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
```

The production Docker image installs the same pinned dependency automatically.

## Deploy to Raspberry Pi

After pushing changes to `main`, set `NATIVE_SSH_TARGET` to your server's SSH
user and host, then run the deploy script from the repository root:

```sh
export NATIVE_SSH_TARGET="<user>@<server-host-or-ip>"
./bin/deploy
```

The script connects to that host, pulls `main`, builds the Docker image on the
Pi, and recreates the `native-app` container. It expects the repository at
`~/apps/native` on the server. The app database and deployment secrets remain
in the server's mounted `storage` and `shared` directories. The server must be
reachable over SSH and have working internet/DNS.

Each deploy also installs a host cron schedule for three rotating Google Drive
SQLite backups: `native-daily.sqlite3` every day at 02:30 and `native-weekly.sqlite3`
on Sunday at 02:45 (Pi local time). The daily run snapshots the primary
production database and checks SQLite integrity. The weekly run copies that
daily snapshot into the weekly slot. At the start of each new four-week cycle,
the previous weekly snapshot is promoted to `native-monthly.sqlite3` before the
weekly slot is replaced. This keeps a daily copy, a weekly copy, and a monthly
slot holding the weekly snapshot from the previous four-week rotation, without
making a separate first-of-month snapshot. Backups
are not active until `rclone` is installed and its `gdrive` remote is authorized
for the deployment account on the Pi. Configure it once over SSH with `rclone
config`, choosing Google Drive and the account that should own the backup files.
The default destination is `gdrive:Native Backups`; set `NATIVE_BACKUP_REMOTE` in
the cron environment if you want a different remote folder. Logs are written to
`storage/backups/backup.log`.

To inspect the schedule and recent results on the Pi:

```sh
sudo cat /etc/cron.d/native-db-backups
tail -n 100 ~/apps/native/storage/backups/backup.log
```

Open `http://127.0.0.1:3000/` to see the most recently saved list. On a fresh
database, the list is empty until you press "Інші фільми". That button fetches
10 new movies and saves them locally. Reloading the page reads the saved list
without calling the movie APIs. Select a title to open its page; the URL
contains its IMDb ID.

Movies are stored once per IMDb ID in `movies`. Every reroll creates rows in
`movie_queue_entries` with a higher priority; the page shows only the rows
with the highest priority. A movie appearing again gets another queue entry
without a duplicate movie row.

Saved English SRT subtitles are split into normalized words. `words` stores each
word once, and `movie_words.frequency` stores how often it appears in a movie.
The initial user is Олег (ID 1). `user_words.status` supports `unseen` (the
default when no row exists), `known`, `unknown`, and `learning`. A movie page
shows the unique word total and the counts for each status. Existing saved
subtitles are indexed when the vocabulary migration runs; later subtitle edits
refresh that movie's word frequencies.

## Random movies in Rails console

Set `TMDB_API_TOKEN` to your TMDB API Read Access Token and `OMDB_API_KEY` to
your OMDb API key. For local development, put them in `config/local_env.rb`:

```ruby
ENV["TMDB_API_TOKEN"] ||= "your TMDB API Read Access Token"
ENV["OMDB_API_KEY"] ||= "your OMDb API key"
ENV["SUBDL_API_KEY"] ||= "your SubDL API key"
```

Rails loads this local file at boot; Git ignores it. You can also set the
variables in your shell environment instead. Keep credentials out of Git.

Opening a movie automatically searches SubDL by its IMDb ID for English SRT
subtitles. The first matching SRT is stored in the local `movies.subtitles`
field and shown on the movie page. Later visits read the saved text without
downloading it again. If no file is found or the request fails, the movie page
stays available and a later visit can retry. SubDL offers a free API key in its
[developer panel](https://subdl.com/developers). Downloaded subtitles are kept
in the local SQLite database, which Git ignores.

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
films. Rerolling makes live API requests and may take several seconds.
