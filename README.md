# Products API

[![CI](https://github.com/juanrojas216/fudo-challenge/actions/workflows/ci.yml/badge.svg)](https://github.com/juanrojas216/fudo-challenge/actions/workflows/ci.yml)

JSON API built on Rack with asynchronous product creation.

Ruby · Sinatra · Puma · SQLite · Sequel

## Getting started

You only need Docker. Clone the repository and create the configuration:

```sh
git clone https://github.com/juanrojas216/fudo-challenge.git
cd fudo-challenge

cat > .env <<EOF
JWT_SECRET=$(openssl rand -hex 32)
EOF
```

Start the API at `http://localhost:9292`:

```sh
docker compose up --build
```

## Usage

In another terminal, register, log in and request a product (requires [jq](https://jqlang.org)):

```sh
curl localhost:9292/register \
  -H "Content-Type: application/json" \
  -d '{"username": "juan", "password": "change-me"}'

TOKEN=$(curl -s localhost:9292/login \
  -H "Content-Type: application/json" \
  -d '{"username": "juan", "password": "change-me"}' | jq -r .access_token)

curl -i localhost:9292/products \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"name": "Coffee"}'
```

The response is `202 Accepted`, with the path of a job in the `Location` header. About five seconds later the job is `completed` and the product is available:

```sh
curl localhost:9292/products -H "Authorization: Bearer $TOKEN"
```

| Endpoint | Description | Token |
|---|---|---|
| `POST /register` | Create a user | No |
| `POST /login` | Get an access token, valid for one hour | No |
| `POST /products` | Request the creation of a product | Yes |
| `GET /products` | List products | Yes |
| `GET /products/:id` | Get a product | Yes |
| `GET /jobs/:id` | Get the status of a creation you requested | Yes |
| `GET /openapi.yaml` | API specification, never cached | No |
| `GET /AUTHORS` | Author, cached for 24 hours | No |

See [`public/openapi.yaml`](public/openapi.yaml) for the full specification.

## How it works

Requests go through a stack of Rack middlewares, defined in [`config.ru`](config.ru), before reaching the Sinatra routes:

```
CommonLogger → Deflater → ErrorHandler → Static → Authentication → JsonBody → Api
```

`POST /products` stores a job that is due in five seconds. A background thread looks for due jobs every half second, and creates each product and completes its job in a single transaction. Jobs live in SQLite, so pending ones survive a restart.

Passwords are hashed with bcrypt. Products are shared by all users, but only the user who requested a product can see its job.

See [`DECISIONS.md`](DECISIONS.md) for the reasons behind the design, a framework comparison and a scaling plan (in Spanish).

## Development

Run the tests and RuboCop:

```sh
docker compose --profile test run --rm --build test
```

Run them automatically before each commit:

```sh
git config core.hooksPath .githooks
```

To work without Docker, install the Ruby version in `.ruby-version` and run:

```sh
bundle install
bundle exec rake
```

## Known limitations

- **Single process:** the worker runs inside the web process. Scaling out would require a separate worker and a client-server database.
- **Retries:** a failing job is retried on every cycle, without a limit or backoff.
- **Tokens:** they cannot be revoked before they expire.
- **Out of scope:** pagination, rate limiting, roles, password recovery and metrics.

## Use of AI

This project was built with Claude Code, which wrote most of the code and tests under my direction. I made the design decisions, and reviewed each stage before moving on to the next one.
