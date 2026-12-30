# frozen_string_literal: true

require "bcrypt"
require_relative "../errors"
require_relative "../models/user"

module Accounts
  USERNAME_FORMAT = /\A[a-z0-9_]{3,30}\z/
  MIN_PASSWORD_LENGTH = 8
  MAX_PASSWORD_BYTES = 72
  UNKNOWN_USER_DIGEST = BCrypt::Password.create("unknown user").to_s

  def self.register(username, password)
    username = username.downcase
    validate!(username, password)

    User.create(username:, password_digest: BCrypt::Password.create(password).to_s)
  rescue Sequel::UniqueConstraintViolation
    raise Errors::Conflict, "username is already taken"
  end

  def self.authenticate!(username, password)
    user = User.first(username: username.downcase)
    digest = user ? user.password_digest : UNKNOWN_USER_DIGEST
    valid_password = BCrypt::Password.new(digest) == password

    raise Errors::Unauthorized, "Invalid username or password" unless user && valid_password

    user
  end

  def self.validate!(username, password)
    unless username.match?(USERNAME_FORMAT)
      raise Errors::Validation, "username must have 3 to 30 letters, numbers or underscores"
    end
    return if password.length >= MIN_PASSWORD_LENGTH && password.bytesize <= MAX_PASSWORD_BYTES

    raise Errors::Validation, "password must have at least 8 characters and at most 72 bytes"
  end
  private_class_method :validate!
end
