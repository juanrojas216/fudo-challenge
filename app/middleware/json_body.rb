# frozen_string_literal: true

require "json"
require_relative "../errors"

class JsonBody
  KEY = "app.json_body"

  def initialize(app)
    @app = app
  end

  def call(env)
    env[KEY] = parse(env["rack.input"]&.read.to_s)

    @app.call(env)
  end

  private

  def parse(body)
    return {} if body.empty?

    body.force_encoding(Encoding::UTF_8)
    raise Errors::BadRequest, "Request body is not valid UTF-8" unless body.valid_encoding?

    json = JSON.parse(body)
    raise Errors::Validation, "Request body must be a JSON object" unless json.is_a?(Hash)

    json
  rescue JSON::ParserError
    raise Errors::BadRequest, "Request body is not valid JSON"
  end
end
