# frozen_string_literal: true

require_relative "../test_helper"

class AccountsTest < DatabaseTest
  def test_concurrent_registrations_create_a_single_user
    results = Array.new(4) { Thread.new { register } }.map(&:value)

    assert_equal 1, results.count(:created)
    assert_equal 3, results.count(:conflict)
    assert_equal 1, User.count
  end

  private

  def register
    create_user
    :created
  rescue Errors::Conflict
    :conflict
  end
end
