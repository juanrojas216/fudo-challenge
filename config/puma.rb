# frozen_string_literal: true

require "logger"
require_relative "../app/worker"

port ENV.fetch("PORT", 9292)
threads 5, 5
workers 0

worker = Worker.new(logger: Logger.new($stdout))

after_booted { worker.start }
after_stopped { worker.stop }
