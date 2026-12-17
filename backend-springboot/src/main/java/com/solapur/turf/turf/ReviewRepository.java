package com.solapur.turf.turf;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface ReviewRepository extends JpaRepository<Review, UUID> {
    List<Review> findByTurfIdOrderByCreatedAtDesc(UUID turfId);

    @Query("SELECT r FROM Review r JOIN FETCH r.user JOIN FETCH r.turf WHERE r.turf.id = :turfId ORDER BY r.createdAt DESC")
    List<Review> findByTurfIdWithUserAndTurfOrderByCreatedAtDesc(@Param("turfId") UUID turfId);

    boolean existsByUserIdAndTurfId(UUID userId, UUID turfId);
    long countByTurfId(UUID turfId);
}
