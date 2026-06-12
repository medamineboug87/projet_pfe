package com.example.project_backend.Repository;

import com.example.project_backend.Entity.MemberWorkoutProposal;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface MemberWorkoutProposalRepository extends JpaRepository<MemberWorkoutProposal, Long> {
    List<MemberWorkoutProposal> findByMemberIdAndStatusOrderByCreatedAtDesc(
            Long memberId, MemberWorkoutProposal.ProposalStatus status);

    List<MemberWorkoutProposal> findByStatusOrderByCreatedAtDesc(
            MemberWorkoutProposal.ProposalStatus status);

    Optional<MemberWorkoutProposal> findByIdAndMemberId(Long id, Long memberId);
}
