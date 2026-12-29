# frozen_string_literal: true

require "sequel"

Sequel.default_timezone = :utc

DB = Sequel.connect(
  ENV.fetch("DATABASE_URL"),
  max_connections: 6,
  timeout: 5_000,
  connect_sqls: ["PRAGMA journal_mode = WAL"]
)
