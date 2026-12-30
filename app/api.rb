# frozen_string_literal: true

require "json"
require "sinatra/base"
require_relative "errors"
require_relative "middleware/authentication"
require_relative "middleware/json_body"
require_relative "models/job"
require_relative "models/product"
require_relative "services/access_token"
require_relative "services/accounts"

class Api < Sinatra::Base
  MAX_NAME_LENGTH = 255

  configure do
    set :show_exceptions, false
    set :raise_errors, true
    set :dump_errors, false
    set :static, false
    set :default_content_type, "application/json"
  end

  def initialize(app = nil, access_token:)
    super(app)
    @access_token = access_token
  end

  post "/register" do
    user = Accounts.register(*required_strings("username", "password"))

    status 201
    JSON.generate(id: user.id, username: user.username)
  end

  post "/login" do
    user = Accounts.authenticate!(*required_strings("username", "password"))

    cache_control :no_store
    JSON.generate(
      access_token: @access_token.issue(user.id),
      token_type: "Bearer",
      expires_in: AccessToken::LIFETIME_IN_SECONDS
    )
  end

  post "/products" do
    job = Job.schedule(product_name, user_id: current_user_id)

    status 202
    headers "location" => "/jobs/#{job.id}"
    job_json(job)
  rescue Sequel::ForeignKeyConstraintViolation
    raise Errors::Unauthorized, "The user no longer exists"
  end

  get "/products" do
    JSON.generate(products: Product.order(:id).map(&:values))
  end

  get "/products/:id" do
    JSON.generate(find!(Product).values)
  end

  get "/jobs/:id" do
    job_json(find!(Job, user_id: current_user_id))
  end

  not_found do
    raise Errors::MethodNotAllowed, allowed_methods if allowed_methods.any?

    raise Errors::NotFound, "Resource not found"
  end

  error(Sinatra::BadRequest) { raise Errors::BadRequest, "Malformed request" }

  private

  def current_user_id = env[Authentication::USER_ID]

  def find!(model, **conditions)
    record = model.first(id: params["id"], **conditions) if storable?(params["id"])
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
