# frozen_string_literal: true

require_relative "../test_helper"

class AuthenticationTest < IntegrationTest
  SECRET = ENV.fetch("JWT_SECRET")
  CLAIMS = { sub: "1", exp: Time.now.to_i + 60 }.freeze

  def test_requests_without_a_token_are_rejected
    get "/unknown"

    assert_error 401, "unauthorized"
    assert_equal "Bearer", last_response["www-authenticate"]
  end

  def test_only_exact_public_paths_skip_authentication
    ["/login/", "//login", "/LOGIN", "/%6Cogin", "/login%2F", "/login/../unknown", "/register/"].each do |path|
      get path

      assert_error 401, "unauthorized"
    end
  end

  def test_other_authorization_schemes_are_rejected
    header "Authorization", "Basic YWRtaW46YWRtaW4="
    get "/unknown"

    assert_error 401, "unauthorized"
  end

  def test_untrusted_tokens_are_rejected
    untrusted_tokens.each do |reason, token|
      header "Authorization", "Bearer #{token}"
      get "/unknown"

      assert_equal 401, last_response.status, reason
    end
  end

  private

  def untrusted_tokens
    {
      "not a JWT" => "garbage",
      "expired" => JWT.encode(CLAIMS.merge(exp: Time.now.to_i - 1), SECRET, "HS256"),
      "without expiration" => JWT.encode(CLAIMS.slice(:sub), SECRET, "HS256"),
      "signed with another secret" => JWT.encode(CLAIMS, "x" * 32, "HS256"),
      "signed with another algorithm" => JWT.encode(CLAIMS, SECRET, "HS512"),
      "unsigned" => JWT.encode(CLAIMS, nil, "none")
    }
  end
end
