class ConfigureInvestmentRoot < ActiveRecord::Migration[8.1]
  def up
    execute "SET LOCAL lock_timeout = '4s'"
    add_column :families, :investment_root_id, :uuid
    add_foreign_key :families, :categories, column: :investment_root_id, on_delete: :nullify
  end

  def down
    remove_foreign_key :families, column: :investment_root_id
    remove_column :families, :investment_root_id
  end
end
