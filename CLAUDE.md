# CLAUDE.md

Rack JSON API with asynchronous product creation. See `README.md` for usage and `DECISIONS.md` for the reasons behind the design.

## Commands

```sh
bundle exec rake                                        # tests and RuboCop
bundle exec rake test                                   # tests only
bundle exec ruby test/integration/products_test.rb      # one file
bundle exec rubocop -a                                  # fix formatting
docker compose --profile test run --rm --build test     # everything, without local Ruby
docker compose up --build                               # run the API, requires .env
```

## Architecture

- `config.ru`: middleware stack and dependency wiring. Order matters.
- `app/api.rb`: Sinatra routes only. Input validation, status codes and JSON.
- `app/middleware/`: errors, authentication and body parsing.
- `app/services/`: accounts and access tokens.
- `app/models/`: Sequel models. Columns come from `db/migrations/`.
- `app/worker.rb`: creates products from due jobs. Started by `config/puma.rb`, never in tests.

## Conventions

- Code, comments, `README.md` and `public/openapi.yaml` are in English. `DECISIONS.md`, `fudo.md`, `tcp.md` and `http.md` are in Spanish.
- Prefer what Rack includes, then a maintained gem, then own code.
- No versions in `Gemfile`. Commit `Gemfile.lock`.
- No global variables, and no comments that repeat the code.
- Configuration and secrets come from environment variables. Never commit `.env`.
- Every behavior change needs a test. Prefer integration tests, which run the whole `config.ru`.

## Things to know

- Report failures by raising a class from `app/errors.rb`. `ErrorHandler` turns it into JSON.
- Every path requires a token unless it is in `Authentication::PUBLIC_PATHS` or served by `Rack::Static`.
- Every route must be documented in `public/openapi.yaml`, or a test fails.
- Jobs belong to a user: always filter them by `current_user_id`. Products are shared.
- Creating a product and completing its job must stay in one transaction.
- Do not wait in tests: give `Worker` a `FixedClock` and call `run_once`.
- Keep Puma in single mode (`workers 0`), because each process would start its own worker.
- Once the project is deployed, add new migrations instead of editing existing ones.
