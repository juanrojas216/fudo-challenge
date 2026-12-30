# frozen_string_literal: true

class Authentication
  PUBLIC_PATHS = ["/login", "/register"].freeze
  USER_ID = "app.user_id"

  def initialize(app, access_token)
    @app = app
    @access_token = access_token
  end

  def call(env)
    env[USER_ID] = @access_token.verify!(bearer_token(env)) unless PUBLIC_PATHS.include?(env["PATH_INFO"])

    @app.call(env)
  end

  private

  def bearer_token(env)
    env["HTTP_AUTHORIZATION"].to_s[/\ABearer (\S+)\z/i, 1]
  end
end
