# frozen_string_literal: true

require_relative "../test_helper"

class ErrorHandlerTest < Minitest::Test
  def test_unexpected_errors_are_logged_but_not_exposed
    log = StringIO.new
    app = ErrorHandler.new(->(_env) { raise "database password is 1234" })

    status, _headers, body = app.call("rack.errors" => log)

    assert_equal 500, status
    refute_includes body.join, "1234"
    assert_includes log.string, "database password is 1234"
  end
end
