# frozen_string_literal: true

require_relative "../test_helper"

class NotFoundTest < IntegrationTest
  def test_unknown_path_returns_a_json_error
    authenticate
    get "/unknown"

    assert_error 404, "not_found"
  end

  def test_malformed_query_returns_a_json_error
    authenticate
    get "/unknown?name=%"

    assert_error 400, "bad_request"
  end
end
