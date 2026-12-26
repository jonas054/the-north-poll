# The North Poll: Copilot instructions

Rails 8.1 app (Ruby 3.4, PostgreSQL) for creating simple live polls. Participants vote on a phone, and results update live. Read `README.md` for product context.

## Commands

Local development (two processes, see `Procfile.dev`):

```bash
bin/rails server -p 3000        # app at http://127.0.0.1:3000
corepack yarn build:watch       # esbuild watcher for app/javascript
```

Tests:

```bash
DISABLE_SPRING=1 bin/rails test   # full suite, 32 runs, all pass; needs yarn on PATH (corepack shim in ~/.local/bin)
ruby -Itest test/models/poll_test.rb                                  # single file
ruby -Itest test/controllers/poll_controller_test.rb -n "/should show a poll/"  # single test by name
```

Lint (CI runs this on push and PR to master):

```bash
bundle exec rubocop
```

## Architecture

- **Models**: `Poll` (has a random `key`, an `editkey` that is a SHA1 of `key` plus the app secret, a `scale`, and `previous_poll_id`/`next_poll_id` for poll series), `Scale` (answer choices, from `Scale.default_lists` or custom), `Vote`. Schema is in `db/schema.rb`.
- **Vote expiry**: `Vote` rows are archived after 12 hours and removed after one month. `Poll.remove_old` and `Vote.remove_old` run as housekeeping on poll create (`do_housekeeping`). `archive_old_votes` runs on show and create_linked.
- **Controllers**: `PollController` handles create, show (vote page), results, and `create_linked/:id` (post-create page with edit and non-edit links). `VoteController` records votes. `/` (`poll#go`) takes a poll code. `/poll` is the create form. `/poll/new` does not exist.
- **Live updates**: `app/views/poll/_polling.html.erb` polls the server every 3000 ms with XHR and replaces the innerHTML of elements with a random `liveupdate-#{rand}` class. Keep that class name generation intact when changing partials.
- **Helpers**: `app/helpers/google_qr.rb` is a vendored QR generator (from google-qr, modified for Ruby 3). Do not lint-fix it heavily or replace it with a gem without asking. `app/helpers/poll_helper.rb` has `to_number` parsing.
- **Assets**: JavaScript is bundled with esbuild (jsbundling-rails) from `app/javascript/application.js` into `app/assets/builds`, which is gitignored. CSS is served by Sprockets/sassc-rails from `app/assets/stylesheets`.

## Styling conventions

- Phone styles are the base and must not change. They use `mm` units (for example `* { font-size: 14mm }` in `application.css`) and are the look the user approved.
- Desktop styles live in a single block at the end of `app/assets/stylesheets/application.css`, under `@media (min-width: 900px) and (hover: hover) and (pointer: fine)`. Do not use width-only queries: phones without a viewport meta tag lay out at about 980px and would match them.
- The layout has no viewport meta tag on purpose. Do not add one without checking that phone looks are unchanged.
- Heroku compiles CSS with SassC (libsass). Do not use `min()` mixing `%` and `px`. Verify with `bundle exec ruby -e 'require "sassc"; SassC::Engine.new(File.read("app/assets/stylesheets/application.css"), style: :expanded).render'` before pushing.

## Deployment

- `git push heroku master` deploys to production. Heroku runs `assets:precompile`, so a stylesheet that compiles locally but fails SassC breaks the deploy. Check the stylesheet first.
- Only push to Heroku when the user asks.

## Style

- Ruby: follow `.rubocop.yml`. Max line length is 90. `.rubocop_todo.yml` lists legacy exceptions. Do not add new exceptions there without a reason.
- Only add comments that explain non-obvious logic.
- Add tests with new behavior, in the existing test files under `test/`.
