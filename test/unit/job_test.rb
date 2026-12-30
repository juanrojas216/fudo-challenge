# frozen_string_literal: true

require_relative "../test_helper"

class JobTest < DatabaseTest
  NOW = Time.utc(2026, 1, 1, 12, 0, 0)

  def setup
    super
    @user = create_user
  end

  def test_is_pending_until_it_has_a_product
    job = create_job
    assert_equal "pending", job.status

    job.update(product_id: Product.create(name: "Coffee").id)
    assert_equal "completed", job.status
  end

  def test_due_includes_jobs_whose_time_has_come
    late = create_job(run_at: NOW - 1)
    exact = create_job(run_at: NOW)
    create_job(run_at: NOW + 0.001)

    assert_equal [late.id, exact.id], Job.due(NOW).select_map(:id)
  end

  def test_due_excludes_completed_jobs
    create_job(product_id: Product.create(name: "Coffee").id)

    assert_empty Job.due(NOW).all
  end

  private

  def create_job(**attributes)
    Job.create(id: SecureRandom.uuid, user_id: @user.id, product_name: "Coffee", run_at: NOW, **attributes)
  end
end
