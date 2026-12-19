# Project Architecture — Solapur Turf Booking Application

## 1. Backend Modular Monolith (`backend-springboot/src/main/java/com/solapur/turf/`)
- **14 Packages (192 Main Java Files):**
  - `admin/`: `AdminController`, `AdminAuditLogController`, `HealthController`, `TestSeederController`, `AdminService`, `AuditLogService`, `DatabaseBackupService`, `AuditLog`, `PlatformSettings`, DTOs/Repos.
  - `auth/`: `AuthController`, `AuthService`, `JwtService`, `JwtAuthenticationFilter`, `RateLimitingFilter`, `SecurityHeadersFilter`, `SecurityAuditService`, `TokenBlacklistService`, `OtpCode`, `RefreshToken`, `RevokedAccessToken`, `UserRole`, DTOs/Repos.
  - `booking/`: `BookingController`, `BookingService`, `BookingExpirationScheduler`, `Booking`, `BookingStatus`, `Coupon`, DTOs/Repos.
  - `common/`: `GlobalExceptionHandler`, `ApiResponse`, `ErrorResponse`, `PageResponse`, `TimeProvider`, `RequestCorrelationFilter`, `TrustedIpResolver`, `AuthorizationUtil`, `FileUploadValidator`, `ValidationUtil`, `BaseEntity`, domain exceptions.
  - `config/`: `SecurityConfig`, `WebConfig`, `RazorpayConfig`, `OpenApiConfig`, `EnvironmentValidator`, `DevDataInitializer`, `JpaAuditingConfig`.
  - `notification/`: `EmailService`, `NotificationService`, `BroadcastNotificationRequest`.
  - `payment/`: `PaymentController`, `PaymentService`, `RazorpayWebhookFilter`, `Transaction`, `PaymentException`, `WebhookEvent`, enums/DTOs/Repos.
  - `refund/`: `RefundController`, `RefundService`, `Refund`, `RefundStatus`, DTOs/Repos.
  - `settlement/`: `SettlementController`, `SettlementService`, `Settlement`, `SettlementItem`, `SettlementStatus`, DTOs/Repos.
  - `team/`: `TeamController`, `TeamService`, `Team`, `TeamMember`, `TeamMemberRole`, DTOs/Repos.
  - `tournament/`: `TournamentController`, `TournamentService`, `Tournament`, `TournamentMatch`, `TournamentRegistration`, enums/DTOs/Repos.
  - `turf/`: `TurfController`, `SlotController`, `OwnerSlotController`, `OwnerController`, `PricingRuleController`, `ReviewController`, `FileController`, corresponding services, entities, enums, DTOs, Repos.
  - `user/`: `UserController`, `UserService`, `User`, DTOs/Repos.
  - `wallet/`: `WalletController`, `WalletService`, `UserWallet`, `WalletTransaction`, `WalletTransactionType`, DTOs/Repos.

## 2. Flutter Client (`solapur_turf_app/lib/`)
- **Core (`core/`):** `app_constants.dart` (`--dart-define` URL/key resolution), `api_client.dart` + `interceptors.dart` (`AuthInterceptor`, `UnauthorizedInterceptor` single-flight refresh, `RetryInterceptor`, `ErrorInterceptor`, `CacheInterceptor`), `token_storage.dart`, `notification_service.dart`, `theme/`, `widgets/`, `utils/`.
- **Routing (`router/app_router.dart`):** GoRouter role-guarded shell & screen navigation (`/auth/*`, `/user/*`, `/owner/*`, `/admin/*`).
- **Features (`features/`):** `admin`, `auth`, `booking`, `owner`, `profile`, `reviews`, `teams`, `tournaments`, `turf`, `user`. (`114` handwritten `.dart` files + `30` generated `.freezed.dart`/`.g.dart` files.)

## 3. PostgreSQL Schema (`src/main/resources/db/migration/`)
- Managed by Flyway (`V1__baseline_schema.sql`, `V2__hardening_and_constraints.sql`, `V3__performance_indexes.sql`), verified with `hibernate.ddl-auto=validate`.
