# frozen_string_literal: true

require_relative "../test_helper"

class ProductsTest < IntegrationTest
  def setup
    super
    authenticate
  end

  def test_product_is_available_only_after_five_seconds
    post_json "/products", name: "Coffee"
    job_path = last_response["location"]

    assert_equal 202, last_response.status
    assert_equal "/jobs/#{json_response[:id]}", job_path
    assert_pending job_path

    run_worker(seconds_from_now: 4.5)
    assert_pending job_path

    run_worker(seconds_from_now: 5)
    assert_completed job_path, "Coffee"
  end

  def test_repeated_names_create_different_products
    2.times { post_json "/products", name: "Coffee" }
    run_worker(seconds_from_now: 5)

    assert_equal %w[Coffee Coffee], product_names
    assert_equal 2, list_products.uniq.size
  end

  def test_names_are_trimmed_and_support_unicode
    post_json "/products", name: "  Café ☕  "
    run_worker(seconds_from_now: 5)

    assert_equal ["Café ☕"], product_names
  end

  def test_name_length_limits
    { "" => 422, "   " => 422, "a" => 202, "a" * 255 => 202, "a" * 256 => 422 }.each do |name, status|
      post_json "/products", name: name

      assert_equal status, last_response.status, "length #{name.length}"
    end
  end

  def test_invalid_bodies_do_not_schedule_anything
    [{}, { name: nil }, { name: 1 }, { name: ["Coffee"] }].each do |body|
      post_json "/products", body

      assert_error 422, "validation_error"
    end
    assert_equal 0, Job.count
  end

  def test_names_with_null_characters_are_rejected
    post_json "/products", name: "a\0b"

    assert_error 422, "validation_error"
  end

  def test_missing_resources_return_not_found
    ["999", "abc", "%00", "%FF", 10**30].each do |id|
      get "/products/#{id}"
      assert_error 404, "not_found"

      get "/jobs/#{id}"

      assert_error 404, "not_found"
    end
  end

  def test_wrong_methods_return_the_allowed_ones
    { "/products" => "GET, HEAD, POST", "/products/1" => "GET, HEAD", "/login" => "POST" }.each do |path, allowed|
      delete path

      assert_error 405, "method_not_allowed"
      assert_equal allowed, last_response["allow"].split(", ").sort.join(", ")
    end
  end

  def test_every_endpoint_requires_authentication
    header "Authorization", nil
    [[:post, "/products"], [:get, "/products"], [:get, "/%70roducts"], [:get, "/products/1"], [:get, "/jobs/1"]]
      .each do |method, path|
        public_send(method, path)

        assert_error 401, "unauthorized"
      end
    assert_equal 0, Job.count
  end

  private

  def run_worker(seconds_from_now:)
    Worker.new(logger: Logger.new(IO::NULL), clock: FixedClock.new(Time.now + seconds_from_now)).run_once
  end

  def product_names
    list_products.map { |product| product[:name] }
  end

  def list_products
    get "/products"
    json_response[:products]
  end

  def assert_pending(job_path)
    assert_empty list_products
    get job_path
    assert_equal ["pending", nil], json_response.values_at(:status, :product_id)
  end

  def assert_completed(job_path, name)
    get job_path
    assert_equal "completed", json_response[:status]

    product = { id: json_response[:product_id], name: name }
    assert_equal [product], list_products

    get "/products/#{product[:id]}"
    assert_equal product, json_response
  end
end
