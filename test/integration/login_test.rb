# frozen_string_literal: true

require_relative "../test_helper"

class LoginTest < IntegrationTest
  def setup
    super
    create_user("juan", password: "correct-password")
  end

  def test_valid_credentials_return_a_working_token
    post_json "/login", username: "juan", password: "correct-password"

    assert_equal 200, last_response.status
    assert_equal "no-store", last_response["cache-control"]
    assert_equal ["Bearer", 3600], json_response.values_at(:token_type, :expires_in)

    header "Authorization", "Bearer #{json_response[:access_token]}"
    get "/unknown"

    assert_error 404, "not_found"
  end

  def test_username_is_case_insensitive
    post_json "/login", username: "JUAN", password: "correct-password"

    assert_equal 200, last_response.status
  end

  def test_wrong_username_and_wrong_password_are_indistinguishable
    post_json "/login", username: "juan", password: "wrong"
    wrong_password = last_response.body
    assert_error 401, "unauthorized"

    post_json "/login", username: "wrong", password: "correct-password"
    assert_error 401, "unauthorized"
    assert_equal wrong_password, last_response.body
  end

  def test_missing_or_non_string_fields_are_rejected
    [{}, { username: "juan" }, { username: "juan", password: 123 }].each do |body|
      post_json "/login", body

      assert_error 422, "validation_error"
    end
  end

  def test_empty_body_is_rejected
    post "/login"

    assert_error 422, "validation_error"
  end

  def test_body_must_be_an_object
    post_json "/login", ["juan"]

    assert_error 422, "validation_error"
  end

  def test_malformed_json_is_rejected
    ['{"username":', "{\"username\": \"\xFF\"}"].each do |body|
      post "/login", body

      assert_error 400, "bad_request"
    end
  end
end
