# frozen_string_literal: true

require_relative "../../config/database"

class Job < Sequel::Model
  unrestrict_primary_key

  dataset_module do
    def due(now)
      where(product_id: nil).where { run_at <= now }.order(:run_at)
    end
  end

  def status
    product_id ? "completed" : "pending"
  end
end
