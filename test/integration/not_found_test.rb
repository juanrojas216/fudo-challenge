# frozen_string_literal: true

require_relative "../test_helper"

class NotFoundTest < IntegrationTest
  def test_unknown_path_returns_a_json_error
    get "/unknown"

    assert_equal 404, last_response.status
    assert_equal "application/json", last_response.media_type
    assert_equal "not_found", json_response.dig(:error, :code)
  end
end
