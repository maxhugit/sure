# Household reporting policy

Install quarterly, flows, finance and peaks in that order using the matching updater. Include the versioned migrations and the locale file. Back up the database and run the new migrations on the assembled image before the first read-only candidate check. On a new deployment, use Rails db:prepare. Run regression.rb via bin/rails runner after migration.

An administrator can select one top-level category in Preferences. The default is empty. On an upgrade from name-based classification, explicitly select the previous category for each household that opted in. Selecting or clearing the root changes all periods without rewriting entries. Renaming a category retains its ID. Deleting the selected category clears the reference.

When the household separates contributions from expenses, positive standard debits and principal payments in that category or its direct children join native investment contributions. Record interest and fees in separate expense categories. A whole unsplit debit cannot be automatically separated. Outside the selected group, the original loan-payment rule applies. Counting investing as spending overrides the category preference. Native transfer and exclusion rules still apply. The largest-expenses list also includes exceptional expenses by design.

The same SQL policy serves totals, trends, budget details, breakdown, ranking and monthly export. The first trend bucket starts at the selected date. Portfolio performance and purchases remain separate measures.
