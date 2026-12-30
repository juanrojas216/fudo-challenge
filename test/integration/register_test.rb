# frozen_string_literal: true

require_relative "../test_helper"

class RegisterTest < IntegrationTest
  def test_registered_user_can_log_in
    register "Juan_1", "s3cret-password"

    assert_equal 201, last_response.status
    assert_equal({ id: User.first.id, username: "juan_1" }, json_response)

    post_json "/login", username: "Juan_1", password: "s3cret-password"
    assert_equal 200, last_response.status
  end

  def test_only_a_bcrypt_hash_of_the_password_is_stored
    register "juan", "s3cret-password"

    digest = User.first.password_digest
    assert_operator BCrypt::Password.new(digest), :==, "s3cret-password"
    refute_includes digest, "s3cret-password"
    refute_includes last_response.body, digest
  end

  def test_usernames_are_unique_regardless_of_case
    register "juan", "s3cret-password"
    register "JUAN", "other-password"

    assert_error 409, "conflict"
    assert_equal 1, User.count
  end

  def test_username_limits
    { "ab" => 422, "abc" => 201, "a" * 30 => 201, "a" * 31 => 422, "with space" => 422, "ab\nc" => 422, "josé" => 422 }
      .each do |username, status|
        register username, "s3cret-password"

        assert_equal status, last_response.status, username
      end
  end

  def test_password_limits
    { "a" * 7 => 422, "a" * 8 => 201, "a" * 72 => 201, "a" * 73 => 422, "é" * 37 => 422 }
      .each_with_index do |(password, status), index|
        register "user_#{index}", password

        assert_equal status, last_response.status, password
      end
  end

  def test_missing_fields_are_rejected
    post_json "/register", username: "juan"

    assert_error 422, "validation_error"
  end

  private

  def register(username, password)
    post_json "/register", username: username, password: password
  end
end
