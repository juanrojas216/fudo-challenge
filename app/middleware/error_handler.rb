# frozen_string_literal: true

require "json"
require_relative "../errors"

class ErrorHandler
  def initialize(app)
    @app = app
  end

  def call(env)
    @app.call(env)
  rescue Errors::Base => e
    respond(e.status, e.code, e.message, e.headers)
  rescue StandardError => e
    env["rack.errors"].puts(e.full_message(highlight: false))
    respond(500, "internal_error", "Internal server error")
  end

  private

  def respond(status, code, message, headers = {})
    body = JSON.generate(error: { code:, message: })
    [status, { "content-type" => "application/json", **headers }, [body]]
  end
end
