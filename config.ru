# frozen_string_literal: true

require_relative "app/api"
require_relative "app/middleware/authentication"
require_relative "app/middleware/error_handler"
require_relative "app/middleware/json_body"
require_relative "app/services/access_token"

access_token = AccessToken.new(secret: ENV.fetch("JWT_SECRET"))

use Rack::CommonLogger
use Rack::Deflater
use ErrorHandler
use Rack::Static,
    root: File.expand_path("public", __dir__),
    urls: ["/openapi.yaml", "/AUTHORS"],
    header_rules: [
      ["/openapi.yaml", { "cache-control" => "no-store" }],
      ["/AUTHORS", { "cache-control" => "public, max-age=86400" }]
    ]
use Authentication, access_token
use JsonBody
run Api.new(access_token:)
