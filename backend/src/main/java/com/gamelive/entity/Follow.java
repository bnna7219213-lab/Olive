package com.gamelive.entity;

import lombok.Data;
import jakarta.persistence.*;
import java.util.Date;

@Data
@Entity
@Table(name = "follows")
public class Follow {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "follower_id", nullable = false)
    private String followerId;   // 关注者ID

    @Column(name = "following_id", nullable = false)
    private String followingId;  // 被关注者ID

    @Column(name = "created_at")
    private Date createdAt;
}
