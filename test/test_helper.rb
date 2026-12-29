# frozen_string_literal: true

require "securerandom"
require "tmpdir"

database_dir = Dir.mktmpdir

ENV["APP_ENV"] = "test"
ENV["DATABASE_URL"] = "sqlite://#{database_dir}/test.sqlite3"

require "json"
require "minitest/autorun"
require "rack/builder"
require "rack/test"
require_relative "../config/database"

Sequel.extension :migration
Sequel::Migrator.run(DB, File.expand_path("../db/migrations", __dir__))

require_relative "../app/models/job"
require_relative "../app/models/product"

Minitest.after_run do
  DB.disconnect
  FileUtils.remove_entry(database_dir)
end

class DatabaseTest < Minitest::Test
  def setup
    Job.dataset.delete
    Product.dataset.delete
  end
end

class IntegrationTest < DatabaseTest
  include Rack::Test::Methods

  APP = Rack::Builder.parse_file(File.expand_path("../config.ru", __dir__))

  def app = APP

  def json_response = JSON.parse(last_response.body, symbolize_names: true)
end
