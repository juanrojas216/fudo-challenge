# frozen_string_literal: true

require_relative "../test_helper"

class OwnershipTest < IntegrationTest
  def setup
    super
    @owner = create_user("owner")
    @job = Job.schedule("Coffee", user_id: @owner.id)
    @job.complete
  end

  def test_owner_can_see_the_job
    authenticate @owner
    get "/jobs/#{@job.id}"

    assert_equal "completed", json_response[:status]
  end

  def test_other_users_cannot_see_the_job
    authenticate create_user("other")
    get "/jobs/#{@job.id}"

    assert_error 404, "not_found"
  end

  def test_products_are_shared
    authenticate create_user("other")
    get "/products/#{@job.product_id}"

    assert_equal "Coffee", json_response[:name]
  end

  def test_a_token_of_a_missing_user_cannot_create_products
    user = create_user("deleted")
    authenticate user
    user.delete
    post_json "/products", name: "Coffee"

    assert_error 401, "unauthorized"
  end
end
