package com.solapur.turf.auth;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface OtpCodeRepository extends JpaRepository<OtpCode, UUID> {

    Optional<OtpCode> findTopByEmailAndIsUsedFalseOrderByCreatedAtDesc(String email);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT o FROM OtpCode o WHERE o.email = :email AND o.isUsed = false ORDER BY o.createdAt DESC")
    List<OtpCode> findActiveByEmailForUpdate(@Param("email") String email);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT o FROM OtpCode o WHERE o.email = :email AND o.purpose = :purpose AND o.isUsed = false ORDER BY o.createdAt DESC")
    List<OtpCode> findActiveByEmailAndPurposeForUpdate(@Param("email") String email, @Param("purpose") String purpose);

    Optional<OtpCode> findTopByEmailAndCodeAndIsUsedFalseOrderByCreatedAtDesc(String email, String code);

    void deleteByEmail(String email);

    void deleteByEmailAndPurpose(String email, String purpose);

    @Modifying
    @Query("DELETE FROM OtpCode o WHERE o.expiry < :cutoff")
    int deleteExpiredBefore(@Param("cutoff") LocalDateTime cutoff);
}
