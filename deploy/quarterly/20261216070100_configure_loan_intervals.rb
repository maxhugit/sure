class ConfigureLoanIntervals < ActiveRecord::Migration[8.1]
  def up
    execute "SET LOCAL lock_timeout = '4s'"
    legacy = column_exists?(:loans, :payment_interval_months)
    unless legacy
      add_column :loans, :payment_interval_months, :integer, limit: 2, null: false, default: 1
      add_check_constraint :loans, "payment_interval_months IN (1, 3)", name: "loan_supported_interval"
    end
    add_column :loans, :level_final_installment, :boolean, null: false, default: false
    # Retain the prior settlement rule only for contracts using the legacy extension.
    execute "UPDATE loans SET level_final_installment = TRUE WHERE payment_interval_months = 3" if legacy
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Retain the interval and contractual rounding settings"
  end
end
