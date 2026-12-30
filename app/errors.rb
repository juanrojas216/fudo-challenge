# frozen_string_literal: true

module Errors
  class Base < StandardError
    def headers = {}
  end

  class BadRequest < Base
    def status = 400
    def code = "bad_request"
  end

  class Unauthorized < Base
    def status = 401
    def code = "unauthorized"
    def headers = { "www-authenticate" => "Bearer" }
  end

  class NotFound < Base
    def status = 404
    def code = "not_found"
  end

  class MethodNotAllowed < Base
    def initialize(allowed_methods)
      super("Method not allowed")
      @allowed_methods = allowed_methods
    end

    def status = 405
    def code = "method_not_allowed"
    def headers = { "allow" => @allowed_methods.join(", ") }
  end

  class Conflict < Base
    def status = 409
    def code = "conflict"
  end

  class Validation < Base
    def status = 422
    def code = "validation_error"
  end
end
