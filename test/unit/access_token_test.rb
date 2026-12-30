# frozen_string_literal: true

require_relative "../test_helper"

class AccessTokenTest < Minitest::Test
  SECRET = "s" * 32

  def test_tokens_expire_after_one_hour
    assert issued_ago(3_590)
    assert_raises(Errors::Unauthorized) { issued_ago(3_601) }
  end

  def test_subject_must_be_a_user_id
    token = JWT.encode({ sub: "admin", exp: Time.now.to_i + 60 }, SECRET, "HS256")

    assert_raises(Errors::Unauthorized) { AccessToken.new(secret: SECRET).verify!(token) }
  end

  def test_short_secrets_are_rejected
    assert_raises(ArgumentError) { AccessToken.new(secret: "s" * 31) }
  end

  private

  def issued_ago(seconds)
    clock = FixedClock.new(Time.now - seconds)
    access_token = AccessToken.new(secret: SECRET, clock:)
    access_token.verify!(access_token.issue(1))
  end
end
