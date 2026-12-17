-- Read-only preflight. Run on staging first; do not repair records automatically.
BEGIN TRANSACTION READ ONLY;
-- Invalid or overnight intervals require review before adding range constraints.
SELECT id, turf_id, booking_date, start_time, end_time FROM bookings WHERE end_time <= start_time;
-- Conflicting non-cancelled bookings, using half-open intervals.
SELECT a.id AS booking_a, b.id AS booking_b, a.turf_id, a.booking_date
FROM bookings a JOIN bookings b ON a.turf_id=b.turf_id AND a.booking_date=b.booking_date
 AND a.id < b.id AND a.start_time < b.end_time AND b.start_time < a.end_time
WHERE a.booking_status NOT IN ('CANCELLED', 'EXPIRED') AND b.booking_status NOT IN ('CANCELLED', 'EXPIRED');
-- Duplicate successful booking payments.
SELECT booking_id, count(*) FROM transactions
WHERE transaction_type='BOOKING_PAYMENT' AND status='SUCCESS' AND booking_id IS NOT NULL
GROUP BY booking_id HAVING count(*) > 1;
-- Duplicate wallet ledger references.
SELECT wallet_id, transaction_reference, count(*) FROM wallet_transactions
WHERE transaction_reference IS NOT NULL GROUP BY wallet_id, transaction_reference HAVING count(*) > 1;
-- Multiple processed refunds.
SELECT booking_id, count(*) FROM refunds WHERE status='PROCESSED'
GROUP BY booking_id HAVING count(*) > 1;
SELECT id FROM bookings WHERE final_amount < 0 OR advance_amount < 0 OR cash_amount < 0;
SELECT id FROM transactions WHERE amount <= 0;
SELECT id FROM wallet_transactions WHERE amount <= 0;
COMMIT;
