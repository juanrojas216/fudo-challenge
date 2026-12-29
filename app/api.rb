# frozen_string_literal: true

require "json"
require "sinatra/base"

class Api < Sinatra::Base
  configure do
    set :show_exceptions, false
    set :raise_errors, true
    set :static, false
    set :default_content_type, "application/json"
  end

  not_found do
    JSON.generate(error: { code: "not_found", message: "Resource not found" })
  end
end
