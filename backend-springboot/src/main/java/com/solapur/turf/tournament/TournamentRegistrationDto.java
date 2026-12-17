package com.solapur.turf.tournament;

import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.turf.SportType;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class TournamentRegistrationDto {
    private UUID id;
    private UUID tournamentId;
    private UUID teamId;
    private String teamName;
    private SportType sportType;
    private String city;
    private PaymentStatus paymentStatus;
    private BigDecimal amountPaid;
    private LocalDateTime registrationDate;
    private String status;
}
