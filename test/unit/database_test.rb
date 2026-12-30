# frozen_string_literal: true

require_relative "../test_helper"

class DatabaseConfigurationTest < DatabaseTest
  def test_uses_write_ahead_logging
    assert_equal "wal", DB.fetch("PRAGMA journal_mode").single_value
  end

  def test_product_name_is_required
    assert_raises(Sequel::NotNullConstraintViolation) { DB[:products].insert(name: nil) }
  end

  def test_job_cannot_reference_a_missing_product
    assert_raises(Sequel::ForeignKeyConstraintViolation) do
      DB[:jobs].insert(id: "job", user_id: create_user.id, product_name: "Coffee", run_at: Time.now, product_id: 999)
    end
  end
end
