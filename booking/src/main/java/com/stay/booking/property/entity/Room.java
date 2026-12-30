package com.stay.booking.property.entity;


import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import org.hibernate.annotations.CreationTimestamp;

@Entity
@Table(name = "rooms")
public class Room {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "hotel_id", nullable = false, updatable = false)
    private Long hotelId;

    @Column(name = "room_number", nullable = false, length = 10)
    private String roomNumber;

    @Enumerated(EnumType.STRING)
    @Column(name = "room_type", nullable = false, length = 10)
    private RoomType roomType;

    @Column(name = "max_guests", nullable = false)
    private int maxGuests;

    @Column(name = "price_per_night", nullable = false, precision = 10, scale = 2)
    private BigDecimal pricePerNight;

    @Column(name = "is_active", nullable = false)
    private boolean active = true;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected Room() {}

    public Room(Long hotelId, String roomNumber, RoomType roomType,
                int maxGuests, BigDecimal pricePerNight) {
        this.hotelId = hotelId;
        this.roomNumber = roomNumber;
        this.roomType = roomType;
        this.maxGuests = maxGuests;
        this.pricePerNight = pricePerNight;
    }

    public void deactivate() { this.active = false; }
    public void changePrice(BigDecimal price) { this.pricePerNight = price; }

    public Long getId() { return id; }
    public Long getHotelId() { return hotelId; }
    public String getRoomNumber() { return roomNumber; }
    public RoomType getRoomType() { return roomType; }
    public int getMaxGuests() { return maxGuests; }
    public BigDecimal getPricePerNight() { return pricePerNight; }
    public boolean isActive() { return active; }
    public Instant getCreatedAt() { return createdAt; }
}