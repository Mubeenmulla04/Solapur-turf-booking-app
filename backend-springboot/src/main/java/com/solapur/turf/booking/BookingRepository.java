package com.solapur.turf.booking;

import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface BookingRepository extends JpaRepository<Booking, UUID> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT b FROM Booking b WHERE b.id = :id")
    Optional<Booking> findByIdForUpdate(@Param("id") UUID id);

    Optional<Booking> findByUserIdAndIdempotencyKey(UUID userId, String idempotencyKey);

    @Query(value = "SELECT b FROM Booking b JOIN FETCH b.turf LEFT JOIN FETCH b.turf.owner JOIN FETCH b.user WHERE b.user.id = :userId",
           countQuery = "SELECT COUNT(b) FROM Booking b WHERE b.user.id = :userId")
    Page<Booking> findByUserId(@Param("userId") UUID userId, Pageable pageable);

    @Query(value = "SELECT b FROM Booking b JOIN FETCH b.turf LEFT JOIN FETCH b.turf.owner JOIN FETCH b.user " +
           "WHERE b.user.id = :userId " +
           "ORDER BY CASE " +
           "WHEN b.bookingStatus = com.solapur.turf.booking.BookingStatus.CONFIRMED THEN 0 " +
           "WHEN b.bookingStatus = com.solapur.turf.booking.BookingStatus.PENDING THEN 1 " +
           "WHEN b.bookingStatus = com.solapur.turf.booking.BookingStatus.CANCELLATION_REQUESTED THEN 2 " +
           "WHEN b.bookingStatus = com.solapur.turf.booking.BookingStatus.COMPLETED THEN 3 " +
           "ELSE 4 END ASC, b.bookingDate DESC, b.startTime DESC, b.createdAt DESC",
           countQuery = "SELECT COUNT(b) FROM Booking b WHERE b.user.id = :userId")
    Page<Booking> findByUserIdOrderedForCustomer(@Param("userId") UUID userId, Pageable pageable);

    @Query(value = "SELECT b FROM Booking b JOIN FETCH b.turf LEFT JOIN FETCH b.turf.owner JOIN FETCH b.user WHERE b.turf.id = :turfId",
           countQuery = "SELECT COUNT(b) FROM Booking b WHERE b.turf.id = :turfId")
    Page<Booking> findByTurfId(@Param("turfId") UUID turfId, Pageable pageable);

    @Query(value = "SELECT b FROM Booking b JOIN FETCH b.turf LEFT JOIN FETCH b.turf.owner JOIN FETCH b.user WHERE b.turf.owner.id = :ownerId",
           countQuery = "SELECT COUNT(b) FROM Booking b WHERE b.turf.owner.id = :ownerId")
    Page<Booking> findByTurfOwnerId(@Param("ownerId") UUID ownerId, Pageable pageable);

    @Query("SELECT b FROM Booking b JOIN FETCH b.turf LEFT JOIN FETCH b.turf.owner JOIN FETCH b.user WHERE b.turf.owner.id = :ownerId")
    List<Booking> findAllByTurfOwnerId(@Param("ownerId") UUID ownerId);

    @EntityGraph(attributePaths = {"turf", "turf.owner", "user"})
    Page<Booking> findByBookingStatus(BookingStatus status, Pageable pageable);

    @Query("SELECT b FROM Booking b WHERE b.turf.id = :turfId AND b.bookingDate = :date " +
           "AND b.bookingStatus NOT IN (com.solapur.turf.booking.BookingStatus.CANCELLED, com.solapur.turf.booking.BookingStatus.EXPIRED)")
    List<Booking> findActiveByTurfIdAndDate(@Param("turfId") UUID turfId, @Param("date") LocalDate date);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT b FROM Booking b WHERE b.turf.id = :turfId " +
           "AND b.bookingDate = :date " +
           "AND b.bookingStatus NOT IN (com.solapur.turf.booking.BookingStatus.CANCELLED, com.solapur.turf.booking.BookingStatus.EXPIRED)")
    List<Booking> findByTurfIdAndDateForUpdate(
            @Param("turfId") UUID turfId,
            @Param("date") LocalDate date);

    @Query("SELECT b FROM Booking b WHERE b.bookingStatus = com.solapur.turf.booking.BookingStatus.PENDING " +
           "AND b.reservedUntil IS NOT NULL AND b.reservedUntil < :now")
    List<Booking> findExpiredPendingReservations(@Param("now") LocalDateTime now);

    @Query("SELECT COUNT(b) FROM Booking b WHERE b.user.id = :userId " +
           "AND b.bookingDate >= :today " +
           "AND b.bookingStatus IN (com.solapur.turf.booking.BookingStatus.PENDING, com.solapur.turf.booking.BookingStatus.CONFIRMED)")
    long countActiveUpcomingByUser(@Param("userId") UUID userId, @Param("today") LocalDate today);

    @Query("SELECT b FROM Booking b WHERE b.turf.owner.id = :ownerId " +
           "AND b.bookingDate BETWEEN :startDate AND :endDate " +
           "AND b.bookingStatus = com.solapur.turf.booking.BookingStatus.COMPLETED " +
           "AND b.paymentStatus IN (com.solapur.turf.payment.PaymentStatus.PAID, com.solapur.turf.payment.PaymentStatus.COMPLETED) " +
           "AND b.settlementId IS NULL " +
           "AND NOT EXISTS (SELECT 1 FROM SettlementItem si WHERE si.booking.id = b.id)")
    List<Booking> findUnsettledCompletedBookings(
            @Param("ownerId") UUID ownerId,
            @Param("startDate") LocalDate startDate,
            @Param("endDate") LocalDate endDate);

    List<Booking> findByTurfOwnerIdAndBookingDateBetweenAndBookingStatus(
            UUID ownerId, LocalDate startDate, LocalDate endDate, BookingStatus status);

    boolean existsByUserIdAndTurfIdAndBookingStatus(UUID userId, UUID turfId, BookingStatus status);

    boolean existsByUserIdAndTurfIdAndBookingStatusIn(UUID userId, UUID turfId, Collection<BookingStatus> statuses);

    boolean existsByUserIdAndTurfId(UUID userId, UUID turfId);

    boolean existsByTurfId(UUID turfId);

    @Query("SELECT COALESCE(SUM(b.finalAmount), 0) FROM Booking b WHERE b.finalAmount IS NOT NULL " +
           "AND b.paymentStatus IN (com.solapur.turf.payment.PaymentStatus.PAID, com.solapur.turf.payment.PaymentStatus.COMPLETED) " +
           "AND b.bookingStatus = com.solapur.turf.booking.BookingStatus.COMPLETED")
    BigDecimal sumTotalRevenue();

    @Query("SELECT FUNCTION('date_trunc', 'month', b.bookingDate), COALESCE(SUM(b.finalAmount), 0) " +
           "FROM Booking b " +
           "WHERE b.bookingDate >= :startDate AND b.finalAmount IS NOT NULL " +
           "AND b.paymentStatus IN (com.solapur.turf.payment.PaymentStatus.PAID, com.solapur.turf.payment.PaymentStatus.COMPLETED) " +
           "AND b.bookingStatus = com.solapur.turf.booking.BookingStatus.COMPLETED " +
           "GROUP BY FUNCTION('date_trunc', 'month', b.bookingDate) " +
           "ORDER BY FUNCTION('date_trunc', 'month', b.bookingDate) ASC")
    List<Object[]> findMonthlyRevenueSince(@Param("startDate") LocalDate startDate);
}
