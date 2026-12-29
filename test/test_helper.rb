# frozen_string_literal: true

ENV["APP_ENV"] = "test"

require "json"
require "minitest/autorun"
require "rack/builder"
require "rack/test"

class IntegrationTest < Minitest::Test
  include Rack::Test::Methods

  APP = Rack::Builder.parse_file(File.expand_path("../config.ru", __dir__))

  def app = APP

  def json_response = JSON.parse(last_response.body, symbolize_names: true)
end
