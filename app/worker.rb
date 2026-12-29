# frozen_string_literal: true

require_relative "models/job"

class Worker
  def initialize(logger:, clock: Time, interval: 0.5)
    @logger = logger
    @clock = clock
    @interval = interval
    @stop_signal = Thread::Queue.new
  end

  def start
    @thread = Thread.new do
      until @stop_signal.closed?
        run_once
        @stop_signal.pop(timeout: @interval)
      end
    end
  end

  def stop
    @stop_signal.close
    @thread&.join
  end

  def run_once
    Job.due(@clock.now).all.each { |job| complete(job) }
  rescue StandardError => e
    @logger.error(e)
  end

  private

  def complete(job)
    job.complete
  rescue StandardError => e
    @logger.error("Job #{job.id} failed: #{e.full_message(highlight: false)}")
  end
end
