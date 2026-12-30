# frozen_string_literal: true

require "json"
require "sinatra/base"

class SinatraApp < Sinatra::Base
  set :default_content_type, "application/json"
  set :static, false

  get "/products" do
    JSON.generate(products: [{ id: 1, name: "Coffee" }])
  end

  post "/products" do
    status 202
    headers "location" => "/jobs/1"
    JSON.generate(status: "pending")
  end

  get "/products/:id" do
    JSON.generate(id: params["id"].to_i, name: "Coffee")
  end

  not_found do
    allowed = self.class.routes.select { |_verb, routes| routes.any? { |pattern, *| pattern.match(request.path_info) } }
    next JSON.generate(error: "not_found") if allowed.empty?

    status 405
    headers "allow" => allowed.keys.join(", ")
    JSON.generate(error: "method_not_allowed")
  end
end

run SinatraApp
