# frozen_string_literal: true

require "minitest/test_task"
require "rubocop/rake_task"

Minitest::TestTask.create(:test) do |task|
  task.test_globs = ["test/**/*_test.rb"]
end

RuboCop::RakeTask.new(:lint)

task default: %i[test lint]
