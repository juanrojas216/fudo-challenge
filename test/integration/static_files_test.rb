# frozen_string_literal: true

require "yaml"
require_relative "../test_helper"

class StaticFilesTest < IntegrationTest
  def test_openapi_is_public_and_never_cached
    get "/openapi.yaml"

    assert_equal 200, last_response.status
    assert_equal "no-store", last_response["cache-control"]
    assert_equal "text/yaml", last_response.media_type
  end

  def test_authors_is_public_and_cached_for_a_day
    get "/AUTHORS"

    assert_equal 200, last_response.status
    assert_equal "public, max-age=86400", last_response["cache-control"]
    assert_equal "Juan Rojas\n", last_response.body
  end

  def test_no_other_file_is_exposed
    ["/AUTHORS.bak", "/AUTHORS/../../.env", "/public/AUTHORS", "/.env", "/config.ru"].each do |path|
      get path

      assert_error 401, "unauthorized"
    end
  end

  def test_openapi_documents_every_route
    get "/openapi.yaml"
    documented = YAML.safe_load(last_response.body)["paths"].flat_map do |path, operations|
      operations.keys.map { |verb| "#{verb.upcase} #{path}" }
    end

    assert_equal (api_routes + ["GET /AUTHORS", "GET /openapi.yaml"]).sort, documented.sort
  end

  private

  def api_routes
    Api.routes.except("HEAD").flat_map do |verb, definitions|
      definitions.map { |pattern, *| "#{verb} #{pattern.to_s.gsub(/:(\w+)/, '{\1}')}" }
    end
  end
end
