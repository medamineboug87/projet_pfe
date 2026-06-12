package com.example.project_backend.Repository;

import com.example.project_backend.Entity.MemberCoachAssignment;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface MemberCoachAssignmentRepository extends JpaRepository<MemberCoachAssignment, Long> {
    Optional<MemberCoachAssignment> findByMemberId(Long memberId);
    List<MemberCoachAssignment> findByCoachId(Long coachId);
    boolean existsByMemberIdAndCoachId(Long memberId, Long coachId);

    long countByCoachId(Long coachId);
}
