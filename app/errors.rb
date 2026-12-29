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

  class Validation < Base
    def status = 422
    def code = "validation_error"
  end
end
