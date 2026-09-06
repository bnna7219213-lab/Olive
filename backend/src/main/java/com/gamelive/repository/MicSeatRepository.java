package com.gamelive.repository;

import com.gamelive.entity.MicSeat;
import com.gamelive.entity.Room;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface MicSeatRepository extends JpaRepository<MicSeat, Long> {

    List<MicSeat> findByRoomOrderBySeatIndex(Room room);

    @Query("SELECT ms FROM MicSeat ms WHERE ms.room.roomId = :roomId ORDER BY ms.seatIndex")
    List<MicSeat> findByRoomId(@Param("roomId") String roomId);

    @Query("SELECT ms FROM MicSeat ms WHERE ms.room.roomId = :roomId AND ms.seatIndex = :seatIndex")
    Optional<MicSeat> findByRoomIdAndSeatIndex(@Param("roomId") String roomId, @Param("seatIndex") Integer seatIndex);

    @Query("SELECT ms FROM MicSeat ms WHERE ms.room.roomId = :roomId AND ms.user.id = :userId")
    Optional<MicSeat> findByRoomIdAndUserId(@Param("roomId") String roomId, @Param("userId") Long userId);

    @Query("SELECT COUNT(ms) FROM MicSeat ms WHERE ms.room.roomId = :roomId AND ms.isOccupied = true")
    int countOccupiedSeats(@Param("roomId") String roomId);

    @Query("SELECT ms FROM MicSeat ms WHERE ms.room.roomId = :roomId AND ms.isOccupied = false AND ms.isLocked = false")
    List<MicSeat> findAvailableSeats(@Param("roomId") String roomId);

    @Modifying
    @Query("UPDATE MicSeat ms SET ms.isOccupied = false, ms.user = null, ms.occupiedTime = null WHERE ms.room.roomId = :roomId AND ms.seatIndex = :seatIndex")
    int clearSeat(@Param("roomId") String roomId, @Param("seatIndex") Integer seatIndex);

    @Modifying
    @Query("UPDATE MicSeat ms SET ms.isOccupied = false, ms.user = null, ms.occupiedTime = null WHERE ms.room.roomId = :roomId")
    int clearAllSeats(@Param("roomId") String roomId);
}
