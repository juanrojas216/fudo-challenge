# frozen_string_literal: true

Sequel.migration do
  change do
    create_table(:products) do
      primary_key :id
      String :name, null: false
    end

    create_table(:jobs) do
      String :id, primary_key: true
      String :product_name, null: false
      DateTime :run_at, null: false
      foreign_key :product_id, :products

      index :run_at, where: { product_id: nil }
    end
  end
end
