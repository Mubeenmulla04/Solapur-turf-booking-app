# Project Overview — Solapur Turf Booking Application (Local Environment)

- **Repository:** `Solapur-turf-booking-app` (`security/production-hardening` at baseline `cf65880`)
- **Backend:** Java 21 LTS, Spring Boot `3.4.0`, Spring Security + JWT (`jjwt 0.12.6`), Spring Data JPA / Hibernate (`open-in-view=false`), Flyway `10.20.1`, Bucket4j `8.10.1`, Razorpay Java SDK `1.4.6` (Test Mode), Firebase Admin `9.2.0`, Apache Tika `2.9.1`, `springdoc-openapi 2.7.0`.
- **Frontend:** Flutter `3.38.7`, Dart `3.10.7`, Riverpod `2.6.1`, Dio `5.9.1`, GoRouter `14.8.1`, Freezed `2.5.8`, `razorpay_flutter 1.4.1`, `flutter_secure_storage 9.2.4`, `geolocator 14.0.2`.
- **Database:** Local PostgreSQL `17.6` (`turf_booking_db` historical preserved, `turf_dev_db` local dev, `turf_test_db` automated `pgtest`).
- **Local Services:** Backend on `http://127.0.0.1:8080/api`, Mailpit SMTP/Web UI on `127.0.0.1:1025`/`8025`, persistent uploads under `backend-springboot/uploads/`, local backups under `.local-dev/backups/`.
- **User Roles:** `USER` (Customer/Player), `OWNER` (Turf Owner), `ADMIN` (Platform Administrator).
- **Primary Goal:** Achieve 100% locally verified functionality, financial accuracy, security, automated test coverage, and zero-defect client/backend integration without any cloud/deployment/paid services.
