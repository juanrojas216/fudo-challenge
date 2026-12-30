# frozen_string_literal: true

require "securerandom"
require_relative "../../config/database"
require_relative "product"
require_relative "user"

class Job < Sequel::Model
  DELAY_IN_SECONDS = 5

  unrestrict_primary_key

  dataset_module do
    def due(now)
      where(product_id: nil).where { run_at <= now }.order(:run_at)
    end
  end

  def self.schedule(product_name, user_id:)
    create(id: SecureRandom.uuid, user_id:, product_name:, run_at: Time.now + DELAY_IN_SECONDS)
  end

  def status
    product_id ? "completed" : "pending"
  end

  def complete
    db.transaction(mode: :immediate) do
      refresh
      update(product_id: Product.create(name: product_name).id) unless product_id
    end
  end
end
