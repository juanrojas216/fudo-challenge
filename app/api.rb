# frozen_string_literal: true

require "json"
require "sinatra/base"
require_relative "errors"
require_relative "middleware/json_body"
require_relative "services/access_token"

class Api < Sinatra::Base
  configure do
    set :show_exceptions, false
    set :raise_errors, true
    set :dump_errors, false
    set :static, false
    set :default_content_type, "application/json"
  end

  def initialize(app = nil, credentials:, access_token:)
    super(app)
    @credentials = credentials
    @access_token = access_token
  end

  post "/login" do
    username, password = required_strings("username", "password")
    @credentials.verify!(username, password)

    cache_control :no_store
    JSON.generate(
      access_token: @access_token.issue(username),
      token_type: "Bearer",
      expires_in: AccessToken::LIFETIME
    )
  end

  not_found { raise Errors::NotFound, "Resource not found" }

  error(Sinatra::BadRequest) { raise Errors::BadRequest, "Malformed request" }

  private

  def required_strings(*names)
    names.map do |name|
      value = env[JsonBody::KEY][name]
      raise Errors::Validation, "#{name} is required and must be a string" unless value.is_a?(String)

      value
    end
  end
end
