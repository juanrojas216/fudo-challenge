# frozen_string_literal: true

require "securerandom"
require "tmpdir"

database_dir = Dir.mktmpdir

ENV["APP_ENV"] = "test"
ENV["JWT_SECRET"] = "test-secret-" * 6
ENV["DATABASE_URL"] = "sqlite://#{database_dir}/test.sqlite3"

require "bcrypt"
require "json"
require "logger"
require "minitest/autorun"
require "rack/builder"
require "rack/test"
require_relative "../config/database"

BCrypt::Engine.cost = BCrypt::Engine::MIN_COST

Sequel.extension :migration
Sequel::Migrator.run(DB, File.expand_path("../db/migrations", __dir__))

require_relative "../app/models/job"
require_relative "../app/models/product"
require_relative "../app/services/accounts"
require_relative "../app/worker"

Minitest.after_run do
  DB.disconnect
  FileUtils.remove_entry(database_dir)
end

class DatabaseTest < Minitest::Test
  def setup
    Job.dataset.delete
    Product.dataset.delete
    User.dataset.delete
  end

  def create_user(username = "juan", password: "correct-password")
    Accounts.register(username, password)
  end
end

FixedClock = Struct.new(:now)

class IntegrationTest < DatabaseTest
  include Rack::Test::Methods

  APP = Rack::Builder.parse_file(File.expand_path("../config.ru", __dir__))

  def app = APP

  def post_json(path, body)
    post path, JSON.generate(body), "CONTENT_TYPE" => "application/json"
  end

  def authenticate(user = create_user)
    header "Authorization", "Bearer #{AccessToken.new(secret: ENV.fetch('JWT_SECRET')).issue(user.id)}"
  end

  def assert_error(status, code)
    assert_equal status, last_response.status
    assert_equal "application/json", last_response.media_type
    assert_equal code, json_response.dig(:error, :code)
  end

  def json_response = JSON.parse(last_response.body, symbolize_names: true)
end
