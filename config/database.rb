# frozen_string_literal: true

require "sequel"

Sequel.default_timezone = :utc

DB = Sequel.connect(
  ENV.fetch("DATABASE_URL"),
  max_connections: 6,
  connect_sqls: ["PRAGMA journal_mode = WAL"],
  # Sequel's own timeout blocks every Ruby thread while it waits for a lock.
  after_connect: ->(connection) { connection.busy_handler_timeout = 5_000 }
)
