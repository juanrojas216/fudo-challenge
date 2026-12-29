# frozen_string_literal: true

require "zlib"
require_relative "../test_helper"

class CompressionTest < IntegrationTest
  def test_responses_are_compressed_when_requested
    authenticate
    header "Accept-Encoding", "gzip"

    { "/products" => 200, "/unknown" => 404, "/AUTHORS" => 200, "/openapi.yaml" => 200 }.each do |path, status|
      get path

      assert_equal [status, "gzip"], [last_response.status, last_response["content-encoding"]], path
      assert_includes last_response["vary"], "Accept-Encoding"
      refute_empty Zlib.gunzip(last_response.body)
    end
  end

  def test_compression_keeps_the_content_intact
    authenticate
    get "/products"
    plain = last_response.body
    header "Accept-Encoding", "gzip"
    get "/products"

    assert_equal plain, Zlib.gunzip(last_response.body)
  end

  def test_responses_are_not_compressed_otherwise
    [nil, "identity", "br", "gzip;q=0"].each do |encoding|
      header "Accept-Encoding", encoding
      get "/AUTHORS"

      assert_nil last_response["content-encoding"], encoding.inspect
      assert_equal "Juan Rojas\n", last_response.body
    end
  end
end
