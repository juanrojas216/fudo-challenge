# frozen_string_literal: true

require "json"

class RackApp
  JSON_HEADERS = { "content-type" => "application/json" }.freeze
  ROUTES = [
    ["GET", %r{\A/products\z}, :list],
    ["POST", %r{\A/products\z}, :create],
    ["GET", %r{\A/products/(\d+)\z}, :show]
  ].freeze

  def call(env)
    matches = ROUTES.filter_map do |verb, pattern, action|
      match = pattern.match(env["PATH_INFO"])
      [verb, action, match.captures] if match
    end
    return respond(404, { error: "not_found" }) if matches.empty?

    _verb, action, captures = matches.find { |verb, *| verb == env["REQUEST_METHOD"] }
    return respond(405, { error: "method_not_allowed" }, "allow" => matches.map(&:first).join(", ")) unless action

    send(action, *captures)
  end

  private

  def list = respond(200, { products: [{ id: 1, name: "Coffee" }] })

  def create = respond(202, { status: "pending" }, "location" => "/jobs/1")

  def show(id) = respond(200, { id: id.to_i, name: "Coffee" })

  def respond(status, body, headers = {})
    [status, JSON_HEADERS.merge(headers), [JSON.generate(body)]]
  end
end

run RackApp.new
