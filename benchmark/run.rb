# frozen_string_literal: true

require "net/http"

VARIANTS = %w[rack roda sinatra].freeze
ROUNDS = 5
SECONDS = 3
URL = "http://127.0.0.1:9292/products"

def monotonic = Process.clock_gettime(Process::CLOCK_MONOTONIC)

def start(variant)
  started_at = monotonic
  pid = spawn({ "APP_ENV" => "production", "RACK_ENV" => "production" },
              "taskset", "-c", "0", "bundle", "exec", "puma", "-t", "5:5", "-w", "0", "-p", "9292", "#{variant}.ru",
              out: File::NULL)
  sleep 0.005 until responding?
  [pid, (monotonic - started_at) * 1000]
end

def responding?
  Net::HTTP.get_response(URI(URL)).is_a?(Net::HTTPOK)
rescue SystemCallError
  false
end

def load_test(seconds)
  output = IO.popen(["taskset", "-c", "2", "wrk", "-t1", "-c5", "-d#{seconds}s", "--latency", URL], &:read)
  abort output if output.match?(/Non-2xx|Socket errors/)

  requests = output[%r{Requests/sec:\s+([\d.]+)}, 1].to_f
  { requests:, p50: milliseconds(output, 50), p99: milliseconds(output, 99) }
end

def milliseconds(output, percentile)
  value, unit = output.match(/#{percentile}%\s+([\d.]+)(us|ms|s)/).captures
  value.to_f * { "us" => 0.001, "ms" => 1, "s" => 1000 }.fetch(unit)
end

def measure(variant)
  pid, boot = start(variant)
  load_test(1)
  result = load_test(SECONDS)
  memory = File.read("/proc/#{pid}/status")[/VmRSS:\s+(\d+)/, 1].to_i / 1024.0
  result.merge(boot:, memory:)
ensure
  Process.kill("TERM", pid)
  Process.wait(pid)
end

def median(values) = values.sort[values.size / 2]

results = Hash.new { |hash, key| hash[key] = [] }
ROUNDS.times { |round| VARIANTS.rotate(round).each { |variant| results[variant] << measure(variant) } }

puts "| Variant | Requests/s (min-max) | p50 ms | p99 ms | Boot ms | Memory MB |", "|---|---|---|---|---|---|"
VARIANTS.each do |variant|
  runs = results[variant]
  requests = runs.map { |run| run[:requests] }
  medians = %i[p50 p99 boot memory].map { |metric| median(runs.map { |run| run[metric] }).round(2) }
  throughput = "#{median(requests).round} (#{requests.min.round}-#{requests.max.round})"
  puts "| #{[variant, throughput, *medians].join(' | ')} |"
end
