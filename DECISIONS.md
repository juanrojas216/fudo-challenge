# Design decisions

Each decision includes what it costs, and when it should be revisited.

## Framework: Sinatra

The same three endpoints, including JSON `404` and `405` responses, were implemented with plain Rack, Roda and Sinatra. Only the HTTP layer was measured, without a database or authentication.

| Variant | Requests/s | p50 | p99 | Boot | Memory | Extra gems | Lines |
|---|---|---|---|---|---|---|---|
| Rack | 13,197 | 0.37 ms | 0.82 ms | 149 ms | 39 MB | 0 | 27 |
| Roda | 12,049 | 0.41 ms | 0.90 ms | 163 ms | 39 MB | 1 | 23 |
| Sinatra | 6,415 | 0.73 ms | 2.06 ms | 202 ms | 43 MB | 7 | 25 |

Median of five interleaved 3-second runs of `GET /products` with 5 connections. Puma ran with one process and five threads, on Ruby 4.1 and a Ryzen 7 7730U, with server and load generator pinned to different cores. "Extra gems" are those needed besides Rack and Puma. To reproduce it:

```sh
docker build -t fudo-benchmark benchmark
docker run --rm fudo-benchmark
```

**Sinatra is the slowest and was still chosen.** It handles half the requests of plain Rack, but that is about 0.08 ms of extra work per request. A login spends around 160 ms in bcrypt alone. In exchange, the routes are written in the most widely known style in Ruby after Rails, and there is no router to maintain.

**Cost:** more dependencies, and `405` responses need a helper.

**Revisit if** the HTTP layer becomes the bottleneck. Roda would be the first candidate: it is almost as fast as plain Rack, with the least code. Only `app/api.rb` would change, because everything else is Rack middleware or plain Ruby.

## Gems first, own code last

The order of preference is: what Rack already includes, then a maintained gem, then own code.

| Need | Solved by |
|---|---|
| Compression | `Rack::Deflater` |
| Static files and their cache headers | `Rack::Static` |
| Request logs | `Rack::CommonLogger` |
| Signing and verifying tokens | `jwt` |
| Hashing passwords | `bcrypt` |
| Queries, migrations and connection pool | `sequel` |

What was written by hand, and why:

| Component | Alternative | Reason |
|---|---|---|
| `Authentication` | `rack-jwt` | Requires `jwt` 2, while this project uses version 3. Its last release is from 2023 |
| `JsonBody` | `Rack::JSONBodyParser` from `rack-contrib` | Ignores bodies without a JSON content type, and its errors have a different format |
| `Worker` | `sidekiq` | Requires Redis, which is too much infrastructure for one kind of job |
| `Worker` | `solid_queue` | Depends on Active Record, Active Job and Railties |
| `ErrorHandler` | None | Translates this application's errors into its own format |

## Asynchronous creation: a jobs table

`POST /products` stores a job that is due in five seconds, and a thread inside the web process looks for due jobs every half second.

- **Pending jobs survive a restart**, unlike an in-memory queue or a sleeping thread.
- **No duplicates or lost products:** creating the product and completing the job happen in one transaction.
- **`202 Accepted`, not `201 Created`:** the product does not exist yet. The `Location` header points to the job.

**Cost:** products appear between 5 and 5.5 seconds later, and failing jobs are retried on every cycle without a limit.

## Database: SQLite

In-memory storage was allowed, but it would lose products and pending jobs on every restart. SQLite avoids that without running another service. It uses write-ahead logging, so the API can read while the worker writes.

Waiting for a lock must not block other Ruby threads. Sequel's default timeout does: under sustained load, a request waiting for the worker's lock also stopped the worker from releasing it, which caused pauses of up to 10 seconds and some `500` responses. `config/database.rb` uses a wait that lets other threads run. The same load test (10 connections for 20 seconds) then completed 22,199 requests without errors, and every job created exactly one product.

**Cost:** one writer at a time, and a single machine.

**Sequel over Active Record:** both escape values and support migrations. Active Record works without Rails, but it brings more than three small tables need.

## Tokens: JWT

Any process can verify a JWT with the secret alone, without a query or a sessions table. An opaque token stored in the database was also a good option: it is simpler and can be revoked at once, but every request would need a query.

**Cost:** a stolen token works until it expires.

**Revisit if** users need to log out or sessions must be closed remotely.

## Caching

- **`openapi.yaml`** uses `no-store`. `no-cache` would still let clients keep a copy, as long as they revalidate it.
- **`AUTHORS`** uses `public, max-age=86400`.
- **No `Rack::ETag` for products:** it saves bandwidth, but the query and the JSON are still computed on every request.

## Security

- **SQL injection:** every query is built by Sequel, which escapes values. No SQL is assembled from user input, and tests try to inject it through names, ids and usernames.
- **Passwords:** bcrypt is slow on purpose and salts each hash. Passwords over 72 bytes are rejected, because bcrypt ignores the rest.
- **Usernames:** login takes the same time and returns the same message whether or not the user exists. Registration does reveal it, through `409 Conflict`.
- **Tokens:** the algorithm is fixed to HS256, so a token cannot choose its own. They last one hour because they cannot be revoked.
- **Private by default:** every path requires a token except the login, the registration and the two static files.
- **Private jobs:** another user's job returns `404`, because `403` would confirm that it exists.

## Scaling plan

Each step adds complexity, so it needs a signal that justifies it.

| Step | Signal | Change |
|---|---|---|
| 0. Today | – | One process, SQLite, worker thread |
| 1. Protect | Public traffic | Rate limiting on login and registration, metrics, pagination, retry limit with backoff |
| 2. Scale out | One process is saturated, or downtime is not acceptable | PostgreSQL, several API instances behind a load balancer, and the worker in its own process |
| 3. Dedicated queue | Many jobs, or several kinds of them | Redis and Sidekiq |
| 4. Scale reads | The database is saturated by queries | Cached product list, then read replicas |

- **Step 2** needs no change in authentication, because any instance can verify a JWT. Workers would claim jobs with `FOR UPDATE SKIP LOCKED`, so that two of them never take the same one.
- **Step 3** loses the single transaction, since the queue and the products live in different systems. Jobs may run more than once, so creation must be idempotent: a unique `job_id` in `products` would reject duplicates. An outbox table would prevent losing a job between saving it and enqueuing it.
- **Step 4** accepts slightly stale lists. The cache would be invalidated when the worker creates a product.
