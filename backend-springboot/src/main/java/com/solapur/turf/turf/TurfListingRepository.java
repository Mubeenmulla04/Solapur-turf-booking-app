package com.solapur.turf.turf;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

@Repository
public interface TurfListingRepository extends JpaRepository<TurfListing, UUID>,
        JpaSpecificationExecutor<TurfListing> {

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT t FROM TurfListing t WHERE t.id = :id")
    java.util.Optional<TurfListing> findByIdForUpdate(@Param("id") UUID id);

    @EntityGraph(attributePaths = {"owner"})
    List<TurfListing> findByIsActiveTrueAndIsVerifiedTrue();

    @Query("SELECT t FROM TurfListing t LEFT JOIN FETCH t.owner ORDER BY t.createdAt DESC")
    List<TurfListing> findAllWithOwnerOrderByCreatedAtDesc();

    List<TurfListing> findByOwnerId(UUID ownerId);

    @EntityGraph(attributePaths = {"owner"})
    List<TurfListing> findByCityIgnoreCaseAndIsActiveTrueAndIsVerifiedTrue(String city);

    @EntityGraph(attributePaths = {"owner"})
    List<TurfListing> findBySportTypeAndIsActiveTrueAndIsVerifiedTrue(SportType sportType);

    @Query(value = "SELECT t.*, (6371.0 * acos(LEAST(1.0, GREATEST(-1.0, " +
                   "cos(radians(:userLat)) * cos(radians(t.latitude)) * cos(radians(t.longitude) - radians(:userLng)) " +
                   "+ sin(radians(:userLat)) * sin(radians(t.latitude)))))) AS distance " +
                   "FROM turf_listings t " +
                   "WHERE t.is_active = true AND t.is_verified = true " +
                   "AND t.latitude IS NOT NULL AND t.longitude IS NOT NULL " +
                   "ORDER BY distance ASC",
           nativeQuery = true)
    List<TurfListing> findNearestTurfs(@Param("userLat") double userLat, @Param("userLng") double userLng);

    /**
     * DB-level filtered query — pushes turf + owner subscription filters to PostgreSQL.
     */
    @Query(value = "SELECT t FROM TurfListing t JOIN FETCH t.owner o WHERE t.isActive = true AND t.isVerified = true " +
                   "AND o.isActive = true " +
                   "AND (((o.subscriptionStatus IS NULL OR UPPER(o.subscriptionStatus) = 'TRIAL') AND o.trialEndsAt IS NOT NULL AND o.trialEndsAt > :now) " +
                   "     OR (UPPER(o.subscriptionStatus) = 'ACTIVE' AND o.subscriptionExpiresAt IS NOT NULL AND o.subscriptionExpiresAt > :now)) " +
                   "AND (:city IS NULL OR LOWER(t.city) = LOWER(CAST(:city AS string))) " +
                   "AND (:sportType IS NULL OR t.sportType = :sportType) " +
                   "AND (:search IS NULL OR LOWER(t.name) LIKE LOWER(CONCAT('%', CAST(:search AS string), '%')) " +
                   "     OR LOWER(t.description) LIKE LOWER(CONCAT('%', CAST(:search AS string), '%')) " +
                   "     OR LOWER(t.address) LIKE LOWER(CONCAT('%', CAST(:search AS string), '%'))) " +
                   "AND (:minPrice IS NULL OR t.hourlyRate >= :minPrice) " +
                   "AND (:maxPrice IS NULL OR t.hourlyRate <= :maxPrice)",
           countQuery = "SELECT COUNT(t) FROM TurfListing t JOIN t.owner o WHERE t.isActive = true AND t.isVerified = true " +
                        "AND o.isActive = true " +
                        "AND (((o.subscriptionStatus IS NULL OR UPPER(o.subscriptionStatus) = 'TRIAL') AND o.trialEndsAt IS NOT NULL AND o.trialEndsAt > :now) " +
                        "     OR (UPPER(o.subscriptionStatus) = 'ACTIVE' AND o.subscriptionExpiresAt IS NOT NULL AND o.subscriptionExpiresAt > :now)) " +
                        "AND (:city IS NULL OR LOWER(t.city) = LOWER(CAST(:city AS string))) " +
                        "AND (:sportType IS NULL OR t.sportType = :sportType) " +
                        "AND (:search IS NULL OR LOWER(t.name) LIKE LOWER(CONCAT('%', CAST(:search AS string), '%')) " +
                        "     OR LOWER(t.description) LIKE LOWER(CONCAT('%', CAST(:search AS string), '%')) " +
                        "     OR LOWER(t.address) LIKE LOWER(CONCAT('%', CAST(:search AS string), '%'))) " +
                        "AND (:minPrice IS NULL OR t.hourlyRate >= :minPrice) " +
                        "AND (:maxPrice IS NULL OR t.hourlyRate <= :maxPrice)")
    Page<TurfListing> findFiltered(
            @Param("city") String city,
            @Param("sportType") SportType sportType,
            @Param("search") String search,
            @Param("minPrice") BigDecimal minPrice,
            @Param("maxPrice") BigDecimal maxPrice,
            @Param("now") LocalDateTime now,
            Pageable pageable);
}

