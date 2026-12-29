# frozen_string_literal: true

require_relative "../test_helper"

class WorkerTest < DatabaseTest
  def setup
    super
    @log = StringIO.new
    @worker = Worker.new(logger: Logger.new(@log), clock: FixedClock.new(Time.now + Job::DELAY + 1), interval: 0.01)
  end

  def test_running_twice_creates_the_product_once
    Job.schedule("Coffee")
    2.times { @worker.run_once }

    assert_equal 1, Product.count
  end

  def test_completing_a_job_concurrently_creates_the_product_once
    id = Job.schedule("Coffee").id
    jobs = Array.new(4) { Job[id] }
    jobs.map { |job| Thread.new { job.complete } }.each(&:join)

    assert_equal 1, Product.count
  end

  def test_a_failing_job_stays_pending_and_does_not_block_the_others
    failing = Job.schedule("Broken")
    Job.schedule("Coffee")
    rejecting_product("Broken") { @worker.run_once }

    assert_equal ["Coffee"], Product.select_map(:name)
    assert_equal "pending", failing.refresh.status
    assert_includes @log.string, failing.id
  end

  def test_runs_in_the_background_until_stopped
    @worker.start
    Job.schedule("Coffee")
    deadline = Time.now + 2
    sleep 0.01 until Product.any? || Time.now > deadline
    @worker.stop
    Job.schedule("Tea")
    sleep 0.05

    assert_equal ["Coffee"], Product.select_map(:name)
  end

  private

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
