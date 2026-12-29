# frozen_string_literal: true

require "jwt"
require_relative "../errors"

class AccessToken
  ALGORITHM = "HS256"
  LIFETIME = 3_600
  MINIMUM_SECRET_BYTES = 32

  def initialize(secret:, clock: Time)
    raise ArgumentError, "JWT_SECRET must have at least 32 bytes" if secret.bytesize < MINIMUM_SECRET_BYTES

    @secret = secret
    @clock = clock
  end

  def issue(username)
    JWT.encode({ sub: username, exp: @clock.now.to_i + LIFETIME }, @secret, ALGORITHM)
  end

  def verify!(token)
    JWT.decode(token, @secret, true, algorithm: ALGORITHM, required_claims: %w[sub exp])
  rescue JWT::DecodeError
    raise Errors::Unauthorized, "Missing or invalid access token"
  end
end
