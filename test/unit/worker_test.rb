# frozen_string_literal: true

require_relative "../test_helper"

class WorkerTest < DatabaseTest
  def setup
    super
    @user = create_user
    @log = StringIO.new
    clock = FixedClock.new(Time.now + Job::DELAY_IN_SECONDS + 1)
    @worker = Worker.new(logger: Logger.new(@log), clock:, interval: 0.01)
  end

  def test_running_twice_creates_the_product_once
    schedule("Coffee")
    2.times { @worker.run_once }

    assert_equal 1, Product.count
  end

  def test_completing_a_job_concurrently_creates_the_product_once
    id = schedule("Coffee").id
    jobs = Array.new(4) { Job[id] }
    jobs.map { |job| Thread.new { job.complete } }.each(&:join)

    assert_equal 1, Product.count
  end

  def test_a_failing_job_stays_pending_and_does_not_block_the_others
    failing = schedule("Broken")
    schedule("Coffee")
    rejecting_product("Broken") { @worker.run_once }

    assert_equal ["Coffee"], Product.select_map(:name)
    assert_equal "pending", failing.refresh.status
    assert_includes @log.string, failing.id
  end

  def test_runs_in_the_background_until_stopped
    @worker.start
    schedule("Coffee")
    deadline = Time.now + 2
    sleep 0.01 until Product.any? || Time.now > deadline
    @worker.stop
    schedule("Tea")
    sleep 0.05

    assert_equal ["Coffee"], Product.select_map(:name)
  end

  private

  def schedule(product_name) = Job.schedule(product_name, user_id: @user.id)

  def rejecting_product(name)
    DB.run(<<~SQL)
      CREATE TRIGGER reject BEFORE INSERT ON products WHEN NEW.name = '#{name}'
      BEGIN SELECT RAISE(ABORT, 'rejected'); END
    SQL
    yield
  ensure
    DB.run("DROP TRIGGER IF EXISTS reject")
  end
end
