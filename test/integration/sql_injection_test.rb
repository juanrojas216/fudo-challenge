# frozen_string_literal: true

require_relative "../test_helper"

class SqlInjectionTest < IntegrationTest
  def setup
    super
    authenticate
  end

  def test_sql_in_a_name_is_stored_as_plain_text
    name = "'); DROP TABLE products; --"
    post_json "/products", name: name
    Job.first.complete

    assert_equal [name], Product.select_map(:name)
  end

  def test_sql_in_an_id_does_not_match_anything
    Product.create(name: "Coffee")

    ["1%20OR%201=1", "'%20OR%20'1'='1"].each do |id|
      get "/products/#{id}"

      assert_error 404, "not_found"
    end
  end

  def test_sql_in_a_username_does_not_bypass_the_password
    post_json "/login", username: "juan' --", password: "wrong"

    assert_error 401, "unauthorized"
  end
end
