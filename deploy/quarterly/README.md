# Loan payment intervals

Deploy with the versioned ConfigureLoanIntervals migration. Run the migration on a backed-up database before validation. It handles existing installations of the earlier SQL extension and clean databases. The old manual SQL step is obsolete. The default interval remains one month. Quarterly contracts require a term divisible by three.

The default amortization settles the residual with the final payment. A fixed-rate quarterly contract using 30/360 can instead keep the last instalment level by adjusting the final interest when the difference is below 100 minor currency units and principal is covered. Existing quarterly contracts from the legacy extension retain that option. Check the lender's rule before enabling it. An early-payment projection does not inherit this adjustment.

The actual debit view uses accessible confirmed split payments in the loan currency, with the principal-only setting enabled. The difference between the debit and principal represents all other amounts debited.

Run period_test.rb with bin/rails runner to check schedules, insurance, rounding, rate changes, precision and simulated early payments.
