# frozen_string_literal: true

require "openssl"
require_relative "../errors"

class Credentials
  def initialize(username:, password:)
    raise ArgumentError, "API_USERNAME and API_PASSWORD are required" if username.empty? || password.empty?

    @username = username
    @password = password
  end

  def verify!(username, password)
    valid_username = OpenSSL.secure_compare(@username, username)
    valid_password = OpenSSL.secure_compare(@password, password)

    raise Errors::Unauthorized, "Invalid username or password" unless valid_username && valid_password
  end
end
