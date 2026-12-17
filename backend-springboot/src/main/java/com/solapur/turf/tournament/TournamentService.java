package com.solapur.turf.tournament;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.payment.Transaction;
import com.solapur.turf.payment.TransactionRepository;
import com.solapur.turf.payment.TransactionStatus;
import com.solapur.turf.payment.TransactionType;
import com.solapur.turf.team.Team;
import com.solapur.turf.team.TeamDto;
import com.solapur.turf.team.TeamRepository;
import com.solapur.turf.turf.SportType;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfListingRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class TournamentService {

    private final TournamentRepository tournamentRepository;
    private final TournamentRegistrationRepository registrationRepository;
    private final TeamRepository teamRepository;
    private final TournamentMatchRepository matchRepository;
    private final TurfListingRepository turfListingRepository;
    private final TransactionRepository transactionRepository;
    private final TimeProvider timeProvider;

    @Transactional(readOnly = true)
    public List<TournamentDto> getActiveTournaments() {
        return mapAllWithCounts(tournamentRepository.findByTournamentStatusNot(TournamentStatus.CANCELLED));
    }

    @Transactional(readOnly = true)
    public List<TournamentDto> getOpenTournaments() {
        return mapAllWithCounts(tournamentRepository.findByRegistrationStatus(RegistrationStatus.OPEN));
    }

    @Transactional(readOnly = true)
    public List<TournamentDto> getTournamentsByStatus(String status) {
        try {
            TournamentStatus tournamentStatus = TournamentStatus.valueOf(status.trim().toUpperCase(Locale.ROOT));
            return mapAllWithCounts(tournamentRepository.findByTournamentStatus(tournamentStatus));
        } catch (IllegalArgumentException e) {
            throw new ApiException("Invalid tournament status: " + status, HttpStatus.BAD_REQUEST);
        }
    }

    @Transactional(readOnly = true)
    public List<TournamentDto> getTournamentsBySport(String sport) {
        try {
            SportType sportType = SportType.valueOf(sport.trim().toUpperCase(Locale.ROOT));
            return mapAllWithCounts(tournamentRepository.findBySportType(sportType));
        } catch (IllegalArgumentException e) {
            throw new ApiException("Invalid sport type: " + sport, HttpStatus.BAD_REQUEST);
        }
    }

    @Transactional(readOnly = true)
    public List<TournamentMatchDto> getMatches(UUID tournamentId) {
        if (!tournamentRepository.existsById(tournamentId)) {
            throw new ApiException("Tournament not found", HttpStatus.NOT_FOUND);
        }
        return matchRepository.findByTournamentIdWithTeamsOrderByRoundAscMatchNumberAsc(tournamentId)
                .stream()
                .map(this::mapMatchToDto)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<TournamentRegistrationDto> getRegisteredTeams(UUID tournamentId) {
        if (!tournamentRepository.existsById(tournamentId)) {
            throw new ApiException("Tournament not found", HttpStatus.NOT_FOUND);
        }
        return registrationRepository.findByTournamentIdWithTeamOrderByRegistrationDateAsc(tournamentId)
                .stream()
                .map(this::mapRegistrationToDto)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public TournamentDto getTournamentById(UUID id) {
        Tournament tournament = tournamentRepository.findByIdWithTurf(id)
                .orElseThrow(() -> new ApiException("Tournament not found", HttpStatus.NOT_FOUND));
        int registeredCount = (int) registrationRepository.countByTournamentId(id);
        return mapToDto(tournament, registeredCount);
    }

    @Transactional
    public TournamentDto createTournament(TournamentDto dto, UUID creatorUserId, UserRole creatorRole) {
        if (dto.getEndDate().isBefore(dto.getStartDate())) {
            throw new ApiException("End date cannot be before start date", HttpStatus.BAD_REQUEST);
        }

        BigDecimal entryFee = dto.getEntryFeePerTeam() != null ? dto.getEntryFeePerTeam() : BigDecimal.ZERO;
        BigDecimal prizeWinner = dto.getPrizePoolWinner() != null ? dto.getPrizePoolWinner() : BigDecimal.ZERO;
        if (entryFee.compareTo(BigDecimal.ZERO) < 0 || prizeWinner.compareTo(BigDecimal.ZERO) < 0) {
            throw new ApiException("Fees and prize pool cannot be negative", HttpStatus.BAD_REQUEST);
        }

        TurfListing turf = null;
        if (dto.getTurfId() != null) {
            turf = turfListingRepository.findById(dto.getTurfId())
                    .orElseThrow(() -> new ApiException("Turf not found", HttpStatus.NOT_FOUND));
            if (creatorRole == UserRole.OWNER
                    && (turf.getOwner() == null || turf.getOwner().getUser() == null
                    || !turf.getOwner().getUser().getId().equals(creatorUserId))) {
                throw new ApiException("You can only create tournaments on your own turfs", HttpStatus.FORBIDDEN);
            }
        }

        LocalDateTime regDeadline = dto.getRegistrationDeadline() != null
                ? dto.getRegistrationDeadline()
                : dto.getStartDate().atStartOfDay();

        Tournament t = Tournament.builder()
                .name(dto.getName().trim())
                .description(dto.getDescription())
                .creatorType(creatorRole != null ? creatorRole.name() : "ADMIN")
                .creatorId(creatorUserId)
                .turf(turf)
                .sportType(dto.getSportType())
                .format(dto.getFormat())
                .maxTeams(dto.getMaxTeams())
                .entryFeePerTeam(entryFee)
                .prizePoolWinner(prizeWinner)
                .prizePoolRunnerUp(dto.getPrizePoolRunnerUp())
                .startDate(dto.getStartDate())
                .endDate(dto.getEndDate())
                .registrationDeadline(regDeadline)
                .registrationStatus(RegistrationStatus.OPEN)
                .tournamentStatus(TournamentStatus.UPCOMING)
                .bannerUrl(dto.getBannerUrl())
                .build();

        Tournament saved = tournamentRepository.save(t);
        return mapToDto(saved, 0);
    }

    @Transactional
    public TournamentRegistrationDto registerTeam(UUID userId, TournamentRegistrationRequest request) {
        Tournament tournament = tournamentRepository.findByIdForUpdate(request.getTournamentId())
                .orElseThrow(() -> new ApiException("Tournament not found", HttpStatus.NOT_FOUND));

        if (tournament.getTournamentStatus() != TournamentStatus.UPCOMING) {
            throw new ApiException("Tournament has already started or ended", HttpStatus.CONFLICT);
        }
        if (tournament.getRegistrationStatus() != RegistrationStatus.OPEN) {
            throw new ApiException("Tournament registration is closed", HttpStatus.CONFLICT);
        }
        if (tournament.getRegistrationDeadline() != null
                && timeProvider.nowDateTime().isAfter(tournament.getRegistrationDeadline())) {
            tournament.setRegistrationStatus(RegistrationStatus.CLOSED);
            tournamentRepository.save(tournament);
            throw new ApiException("Tournament registration deadline has passed", HttpStatus.CONFLICT);
        }

        Team team = teamRepository.findByIdWithCaptain(request.getTeamId())
                .filter(Team::isActive)
                .orElseThrow(() -> new ApiException("Team not found", HttpStatus.NOT_FOUND));

        if (!team.getCaptain().getId().equals(userId)) {
            throw new ApiException("Only team captains can register", HttpStatus.FORBIDDEN);
        }

        if (registrationRepository.existsByTournamentIdAndTeamId(tournament.getId(), team.getId())) {
            throw new ApiException("Team is already registered for this tournament", HttpStatus.CONFLICT);
        }

        long currentCount = registrationRepository.countByTournamentId(tournament.getId());
        if (currentCount >= tournament.getMaxTeams()) {
            tournament.setRegistrationStatus(RegistrationStatus.FULL);
            tournamentRepository.save(tournament);
            throw new ApiException("Tournament is already full", HttpStatus.CONFLICT);
        }

        BigDecimal entryFee = tournament.getEntryFeePerTeam() != null ? tournament.getEntryFeePerTeam() : BigDecimal.ZERO;
        BigDecimal amountPaid = BigDecimal.ZERO;
        String paymentReference = null;

        if (entryFee.compareTo(BigDecimal.ZERO) > 0) {
            if (request.getPaymentReference() == null || request.getPaymentReference().isBlank()) {
                throw new ApiException("Entry fee payment is required before registering", HttpStatus.PAYMENT_REQUIRED);
            }
            String ref = request.getPaymentReference().trim();
            Transaction tx = transactionRepository.findByGatewayOrderIdForUpdate(ref)
                    .or(() -> transactionRepository.findByGatewayPaymentId(ref))
                    .orElseThrow(() -> new ApiException("Verified tournament payment transaction not found", HttpStatus.PAYMENT_REQUIRED));

            if (!tx.getUser().getId().equals(userId)) {
                throw new ApiException("Payment transaction does not belong to you", HttpStatus.FORBIDDEN);
            }
            if (tx.getTransactionType() != TransactionType.TOURNAMENT_FEE) {
                throw new ApiException("Payment transaction is not a tournament registration fee", HttpStatus.BAD_REQUEST);
            }
            if (tx.getStatus() != TransactionStatus.SUCCESS) {
                throw new ApiException("Tournament entry fee payment has not been captured", HttpStatus.PAYMENT_REQUIRED);
            }
            if (tx.getAmount() == null || tx.getAmount().compareTo(entryFee) < 0) {
                throw new ApiException("Paid amount is less than required tournament entry fee", HttpStatus.BAD_REQUEST);
            }
            if (registrationRepository.existsByPaymentReference(tx.getGatewayOrderId())) {
                throw new ApiException("This payment transaction has already been redeemed", HttpStatus.CONFLICT);
            }
            amountPaid = tx.getAmount();
            paymentReference = tx.getGatewayOrderId();
        }

        TournamentRegistration registration = TournamentRegistration.builder()
                .tournament(tournament)
                .team(team)
                .paymentStatus(PaymentStatus.PAID)
                .amountPaid(amountPaid)
                .paymentReference(paymentReference)
                .status("REGISTERED")
                .registrationDate(timeProvider.nowDateTime())
                .build();

        TournamentRegistration saved = registrationRepository.save(registration);

        long updatedCount = currentCount + 1;
        if (updatedCount >= tournament.getMaxTeams()) {
            tournament.setRegistrationStatus(RegistrationStatus.FULL);
            tournamentRepository.save(tournament);
        }

        return mapRegistrationToDto(saved);
    }

    @Transactional
    public List<TournamentMatchDto> generateKnockoutBracket(UUID tournamentId, UUID callerId, boolean isAdmin) {
        Tournament tournament = tournamentRepository.findByIdForUpdate(tournamentId)
                .orElseThrow(() -> new ApiException("Tournament not found", HttpStatus.NOT_FOUND));

        if (!isAdmin && !tournament.getCreatorId().equals(callerId)) {
            throw new ApiException("Only the tournament creator or an admin can generate the bracket", HttpStatus.FORBIDDEN);
        }
        if (matchRepository.existsByTournamentId(tournamentId)) {
            throw new ApiException("Tournament bracket has already been generated", HttpStatus.CONFLICT);
        }

        List<TournamentRegistration> registrations = registrationRepository
                .findByTournamentIdWithTeamOrderByRegistrationDateAsc(tournamentId);
        List<Team> teams = registrations.stream().map(TournamentRegistration::getTeam).collect(Collectors.toList());
        int numTeams = teams.size();
        if (numTeams < 2) {
            throw new ApiException("At least 2 registered teams are required to generate a bracket", HttpStatus.BAD_REQUEST);
        }

        Collections.shuffle(teams);

        int rounds = (int) Math.ceil(Math.log(numTeams) / Math.log(2));
        int totalSlots = 1 << rounds;
        int numByes = totalSlots - numTeams;
        int numPlaying = numTeams - numByes; // Always even

        Map<String, TournamentMatch> bracketGrid = new HashMap<>();
        List<TournamentMatch> allMatches = new ArrayList<>();

        for (int r = 1; r <= rounds; r++) {
            int matchesInRound = totalSlots >> r;
            for (int m = 1; m <= matchesInRound; m++) {
                TournamentMatch match = TournamentMatch.builder()
                        .tournament(tournament)
                        .round(r)
                        .matchNumber(m)
                        .status("UPCOMING")
                        .build();
                bracketGrid.put(r + ":" + m, match);
                allMatches.add(match);
            }
        }

        int r1MatchCount = totalSlots >> 1;
        int playingIdx = 0;
        int byeTeamIdx = numPlaying;

        for (int matchNum = 1; matchNum <= r1MatchCount; matchNum++) {
            TournamentMatch r1Match = bracketGrid.get("1:" + matchNum);
            if (playingIdx < numPlaying) {
                r1Match.setTeamA(teams.get(playingIdx++));
                r1Match.setTeamB(teams.get(playingIdx++));
            } else if (byeTeamIdx < numTeams) {
                Team byeTeam = teams.get(byeTeamIdx++);
                r1Match.setTeamA(byeTeam);
                r1Match.setWinner(byeTeam);
                r1Match.setStatus("COMPLETED");
                if (rounds > 1) {
                    TournamentMatch r2Match = bracketGrid.get("2:" + ((matchNum + 1) / 2));
                    if (matchNum % 2 != 0) {
                        r2Match.setTeamA(byeTeam);
                    } else {
                        r2Match.setTeamB(byeTeam);
                    }
                }
            }
        }

        List<TournamentMatch> saved = matchRepository.saveAll(allMatches);
        tournament.setRegistrationStatus(RegistrationStatus.CLOSED);
        tournament.setTournamentStatus(TournamentStatus.ONGOING);
        tournamentRepository.save(tournament);

        saved.sort((a, b) -> {
            int cmp = Integer.compare(a.getRound(), b.getRound());
            return cmp != 0 ? cmp : Integer.compare(a.getMatchNumber(), b.getMatchNumber());
        });
        return saved.stream().map(this::mapMatchToDto).collect(Collectors.toList());
    }

    @Transactional
    public TournamentMatchDto updateMatchResult(
            UUID tournamentId, UUID matchId, Integer scoreA, Integer scoreB, UUID callerId, boolean isAdmin) {
        if (scoreA == null || scoreB == null || scoreA < 0 || scoreB < 0) {
            throw new ApiException("Match scores must be non-negative integers", HttpStatus.BAD_REQUEST);
        }
        if (scoreA.equals(scoreB)) {
            throw new ApiException("Knockout matches cannot end in a draw", HttpStatus.BAD_REQUEST);
        }

        TournamentMatch match = matchRepository.findByIdWithTeamsAndTournament(matchId)
                .orElseThrow(() -> new ApiException("Match not found", HttpStatus.NOT_FOUND));

        if (!match.getTournament().getId().equals(tournamentId)) {
            throw new ApiException("Match does not belong to this tournament", HttpStatus.NOT_FOUND);
        }

        Tournament tournament = match.getTournament();
        if (!isAdmin && !tournament.getCreatorId().equals(callerId)) {
            throw new ApiException("Only the tournament creator or an admin can update scores", HttpStatus.FORBIDDEN);
        }
        if ("COMPLETED".equalsIgnoreCase(match.getStatus())) {
            throw new ApiException("Match result has already been recorded", HttpStatus.CONFLICT);
        }
        if (match.getTeamA() == null || match.getTeamB() == null) {
            throw new ApiException("Both competing teams must be determined before scoring", HttpStatus.CONFLICT);
        }

        match.setScoreA(scoreA);
        match.setScoreB(scoreB);
        match.setStatus("COMPLETED");

        Team winner = scoreA > scoreB ? match.getTeamA() : match.getTeamB();
        match.setWinner(winner);

        TournamentMatch updated = matchRepository.save(match);
        promoteWinnerOrComplete(updated, winner);
        return mapMatchToDto(updated);
    }

    private void promoteWinnerOrComplete(TournamentMatch completedMatch, Team winner) {
        UUID tournamentId = completedMatch.getTournament().getId();
        List<TournamentMatch> allMatches = matchRepository
                .findByTournamentIdWithTeamsOrderByRoundAscMatchNumberAsc(tournamentId);
        int maxRound = allMatches.stream().mapToInt(TournamentMatch::getRound).max().orElse(completedMatch.getRound());

        int currentRound = completedMatch.getRound();
        if (currentRound >= maxRound) {
            Tournament tournament = completedMatch.getTournament();
            tournament.setTournamentStatus(TournamentStatus.COMPLETED);
            tournamentRepository.save(tournament);
            return;
        }

        int currentNum = completedMatch.getMatchNumber();
        int nextRound = currentRound + 1;
        int nextMatchNum = (currentNum + 1) / 2;

        TournamentMatch nextMatch = allMatches.stream()
                .filter(m -> m.getRound() == nextRound && m.getMatchNumber() == nextMatchNum)
                .findFirst()
                .orElseGet(() -> TournamentMatch.builder()
                        .tournament(completedMatch.getTournament())
                        .round(nextRound)
                        .matchNumber(nextMatchNum)
                        .status("UPCOMING")
                        .build());

        if (currentNum % 2 != 0) {
            nextMatch.setTeamA(winner);
        } else {
            nextMatch.setTeamB(winner);
        }

        matchRepository.save(nextMatch);
    }

    private List<TournamentDto> mapAllWithCounts(List<Tournament> tournaments) {
        if (tournaments.isEmpty()) {
            return List.of();
        }
        List<UUID> ids = tournaments.stream().map(Tournament::getId).collect(Collectors.toList());
        Map<UUID, Integer> counts = new HashMap<>();
        for (Object[] row : registrationRepository.countGroupedByTournamentIds(ids)) {
            counts.put((UUID) row[0], ((Number) row[1]).intValue());
        }
        return tournaments.stream()
                .map(t -> mapToDto(t, counts.getOrDefault(t.getId(), 0)))
                .collect(Collectors.toList());
    }

    private TournamentDto mapToDto(Tournament t, int registeredCount) {
        return TournamentDto.builder()
                .id(t.getId())
                .name(t.getName())
                .description(t.getDescription())
                .turfId(t.getTurf() != null ? t.getTurf().getId() : null)
                .turfName(t.getTurf() != null ? t.getTurf().getName() : null)
                .creatorId(t.getCreatorId())
                .creatorType(t.getCreatorType())
                .sportType(t.getSportType())
                .format(t.getFormat())
                .maxTeams(t.getMaxTeams())
                .registeredTeams(registeredCount)
                .entryFeePerTeam(t.getEntryFeePerTeam())
                .prizePoolWinner(t.getPrizePoolWinner())
                .prizePoolRunnerUp(t.getPrizePoolRunnerUp())
                .startDate(t.getStartDate())
                .endDate(t.getEndDate())
                .registrationDeadline(t.getRegistrationDeadline())
                .registrationStatus(t.getRegistrationStatus())
                .tournamentStatus(t.getTournamentStatus())
                .bannerUrl(t.getBannerUrl())
                .build();
    }

    private TournamentMatchDto mapMatchToDto(TournamentMatch m) {
        Team winner = m.getWinner();
        return TournamentMatchDto.builder()
                .id(m.getId())
                .tournamentId(m.getTournament().getId())
                .round(m.getRound())
                .matchNumber(m.getMatchNumber())
                .teamA(mapSafeTeamSummary(m.getTeamA()))
                .teamB(mapSafeTeamSummary(m.getTeamB()))
                .winnerId(winner != null ? winner.getId() : null)
                .winner(winner != null ? TournamentMatchDto.TeamSummary.builder()
                        .id(winner.getId())
                        .name(winner.getName())
                        .build() : null)
                .scoreA(m.getScoreA())
                .scoreB(m.getScoreB())
                .status(m.getStatus())
                .scheduledStartTime(m.getScheduledStartTime())
                .courtNumber(m.getCourtNumber())
                .build();
    }

    private TeamDto mapSafeTeamSummary(Team team) {
        if (team == null) {
            return null;
        }
        return TeamDto.builder()
                .id(team.getId())
                .name(team.getName())
                .sportType(team.getSportType())
                .city(team.getCity())
                .logoUrl(team.getLogoUrl())
                .isActive(team.isActive())
                .build();
    }

    private TournamentRegistrationDto mapRegistrationToDto(TournamentRegistration reg) {
        Team team = reg.getTeam();
        return TournamentRegistrationDto.builder()
                .id(reg.getId())
                .tournamentId(reg.getTournament().getId())
                .teamId(team.getId())
                .teamName(team.getName())
                .sportType(team.getSportType())
                .city(team.getCity())
                .paymentStatus(reg.getPaymentStatus())
                .amountPaid(reg.getAmountPaid())
                .registrationDate(reg.getRegistrationDate())
                .status(reg.getStatus())
                .build();
    }
}
