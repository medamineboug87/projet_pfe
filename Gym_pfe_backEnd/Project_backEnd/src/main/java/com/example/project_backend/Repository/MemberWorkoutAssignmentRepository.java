package com.example.project_backend.Repository;

import com.example.project_backend.Entity.MemberWorkoutAssignment;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface MemberWorkoutAssignmentRepository extends JpaRepository<MemberWorkoutAssignment, Long> {
    Optional<MemberWorkoutAssignment> findByMemberId(Long memberId);
}
