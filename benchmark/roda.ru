# frozen_string_literal: true

require "json"
require "roda"

class RodaApp < Roda
  plugin :default_headers, "content-type" => "application/json"
  plugin :not_allowed
  plugin :status_handler
  status_handler(404) { JSON.generate(error: "not_found") }
  status_handler(405, keep_headers: ["allow"]) { JSON.generate(error: "method_not_allowed") }

  route do |r|
    r.is "products" do
      r.get { JSON.generate(products: [{ id: 1, name: "Coffee" }]) }
      r.post do
        response.status = 202
        response["location"] = "/jobs/1"
        JSON.generate(status: "pending")
      end
    end

    r.is "products", Integer do |id|
      r.get { JSON.generate(id: id, name: "Coffee") }
    end
  end
end

run RodaApp.freeze.app
