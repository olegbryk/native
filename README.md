
# Native

Learn English through movies and YouTube videos. Review vocabulary before
watching, so you can follow the story with fewer interruptions.
https://nativedu.com/
<img width="1789" height="891" alt="Screenshot 2026-12-10 at 16 25 09" src="https://github.com/user-attachments/assets/6d9aeae2-824c-4150-88fb-d3a2a06e82a9" />

## Run locally

Requires Ruby 3.4.8. Run `bin/setup`, then `bin/rails server` and open
<http://localhost:3000>.

Google sign-in requires `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`. Configure
the OAuth callback as `https://<app-host>/auth/google_oauth2/callback` (use
`http://localhost:3000/auth/google_oauth2/callback` locally) and set `APP_URL`
to the public app origin in production. Keep credentials out of Git.

Movie search and subtitle features also use TMDB, OMDb, and SubDL API keys.
Set `TMDB_API_TOKEN`, `OMDB_API_KEY`, and `SUBDL_API_KEY` in the environment or
in the ignored `config/local_env.rb` file.

## Deploy

After pushing to `main`, set `NATIVE_SSH_TARGET` and run `./bin/deploy`:

```sh
export NATIVE_SSH_TARGET="<user>@<server-host-or-ip>"
./bin/deploy
```

The server must have the repository at `~/apps/native`, Docker, and SSH access.
The script builds and restarts the app and installs daily and weekly SQLite
backups to Google Drive. Backups require an authorized `rclone` remote. Logs are
in `storage/backups/backup.log`.

## Tests

Run the RSpec suite with `bundle exec rspec`.

See [AI_CONTEXT.md](AI_CONTEXT.md) for architecture, maintenance tasks, and
additional implementation details.
