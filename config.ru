# frozen_string_literal: true

require_relative "app/api"
require_relative "app/middleware/authentication"
require_relative "app/middleware/error_handler"
require_relative "app/middleware/json_body"
require_relative "app/services/access_token"
require_relative "app/services/credentials"

access_token = AccessToken.new(secret: ENV.fetch("JWT_SECRET"))
credentials = Credentials.new(username: ENV.fetch("API_USERNAME"), password: ENV.fetch("API_PASSWORD"))

use Rack::CommonLogger
use ErrorHandler
use Authentication, access_token
use JsonBody
run Api.new(credentials:, access_token:)
