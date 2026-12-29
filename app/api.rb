# frozen_string_literal: true

require "json"
require "sinatra/base"
require_relative "errors"
require_relative "middleware/json_body"
require_relative "models/job"
require_relative "models/product"
require_relative "services/access_token"

class Api < Sinatra::Base
  MAX_NAME_LENGTH = 255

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

  post "/products" do
    job = Job.schedule(product_name)

    status 202
    headers "location" => "/jobs/#{job.id}"
    job_json(job)
  end

  get "/products" do
    JSON.generate(products: Product.order(:id).map(&:values))
  end

  get "/products/:id" do
    JSON.generate(find!(Product).values)
  end

  get "/jobs/:id" do
    job_json(find!(Job))
  end

  not_found do
    raise Errors::MethodNotAllowed, allowed_methods if allowed_methods.any?

    raise Errors::NotFound, "Resource not found"
  end

  error(Sinatra::BadRequest) { raise Errors::BadRequest, "Malformed request" }

  private

  def find!(model)
    record = model.first(id: params["id"]) if storable?(params["id"])
    record || raise(Errors::NotFound, "#{model} not found")
  end

  def job_json(job)
    JSON.generate(id: job.id, status: job.status, product_id: job.product_id)
  end

  def allowed_methods
    self.class.routes.select { |_verb, routes| routes.any? { |pattern, *| pattern.match(request.path_info) } }.keys
  end

  def product_name
    name = required_strings("name").first.strip
    return name if name.length.between?(1, MAX_NAME_LENGTH)

    raise Errors::Validation, "name must have between 1 and #{MAX_NAME_LENGTH} characters"
  end

  def storable?(value)
    value.is_a?(String) && value.valid_encoding? && !value.include?("\0")
  end

  def required_strings(*names)
    names.map do |name|
      value = env[JsonBody::KEY][name]
      raise Errors::Validation, "#{name} is required and must be a string" unless storable?(value)

      value
    end
  end
end
