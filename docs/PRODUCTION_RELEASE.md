# Production release gates

Do not merge or deploy until verified.

- [ ] Rotate exposed credentials and JWT key; review Git history.
- [ ] Configure prod profile, DB_URL, DB_USERNAME, DB_PASSWORD, JWT_SECRET, RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET, RAZORPAY_WEBHOOK_SECRET, ALLOWED_ORIGINS, mail and Firebase credentials via secret manager.
- [ ] Use HTTPS, private PostgreSQL, persistent backup/upload storage and trusted proxy configuration.
- [ ] Restore database backup into staging; review and apply schema/index migrations; keep Hibernate validate.
- [ ] Pass Maven verify, Flutter analyze/test and APK build.
- [ ] Test real PostgreSQL concurrent bookings and rescheduling.
- [ ] Verify gateway capture, amount, ownership, duplicate callbacks and late payments.
- [ ] Reconcile wallet ledger, refunds and historical partial payments.
- [ ] Test all roles and full online/pay-at-venue flows.
- [ ] Load test representative peak traffic for 1,000 bookings/day.
- [ ] Verify backup encryption, retention, offsite upload and restore.
- [ ] Configure monitoring for errors, latency, payments, database connections and disk.
- [ ] Review and approve draft PR before merging.
- [ ] Build tagged Docker image, deploy staging first, retain previous image and tested database recovery plan.
- [ ] Configure Android signing outside Git, production API URL and Firebase; verify Play Console requirements, privacy policy, data safety and account deletion; test signed app bundle internally before publication.

Starting infrastructure estimate: 2 vCPU, 4 GB RAM, PostgreSQL and HTTPS reverse proxy; benchmark before committing to capacity. No deployment or hosting purchase is authorized by this document.
