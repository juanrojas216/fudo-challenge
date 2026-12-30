# frozen_string_literal: true

require "jwt"
require_relative "../errors"

class AccessToken
  ALGORITHM = "HS256"
  LIFETIME_IN_SECONDS = 3_600
  MINIMUM_SECRET_BYTES = 32

  def initialize(secret:, clock: Time)
    raise ArgumentError, "JWT_SECRET must have at least 32 bytes" if secret.bytesize < MINIMUM_SECRET_BYTES

    @secret = secret
    @clock = clock
  end

  def issue(user_id)
    JWT.encode({ sub: user_id.to_s, exp: @clock.now.to_i + LIFETIME_IN_SECONDS }, @secret, ALGORITHM)
  end

  def verify!(token)
    payload, = JWT.decode(token, @secret, true, algorithm: ALGORITHM, required_claims: %w[sub exp])
    Integer(payload["sub"])
  rescue JWT::DecodeError, ArgumentError, TypeError
    raise Errors::Unauthorized, "Missing or invalid access token"
  end
end
