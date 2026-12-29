# frozen_string_literal: true

require_relative "../test_helper"

class AccessTokenTest < Minitest::Test
  SECRET = "s" * 32

  def test_tokens_expire_after_one_hour
    assert issued_ago(3_590)
    assert_raises(Errors::Unauthorized) { issued_ago(3_601) }
  end

  def test_short_secrets_are_rejected
    assert_raises(ArgumentError) { AccessToken.new(secret: "s" * 31) }
  end

  private

  def issued_ago(seconds)
    clock = Struct.new(:now).new(Time.now - seconds)
    access_token = AccessToken.new(secret: SECRET, clock:)
    access_token.verify!(access_token.issue("admin"))
  end
end
