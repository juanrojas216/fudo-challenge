# frozen_string_literal: true

class Authentication
  PUBLIC_PATH = "/login"

  def initialize(app, access_token)
    @app = app
    @access_token = access_token
  end

  def call(env)
    @access_token.verify!(bearer_token(env)) unless env["PATH_INFO"] == PUBLIC_PATH

    @app.call(env)
  end

  private

  def bearer_token(env)
    env["HTTP_AUTHORIZATION"].to_s[/\ABearer (\S+)\z/i, 1]
  end
end
