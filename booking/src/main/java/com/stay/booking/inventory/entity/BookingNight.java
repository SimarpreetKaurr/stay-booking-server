package com.stay.booking.inventory.entity;


import jakarta.persistence.*;
import java.time.LocalDate;

@Entity
@Table(name = "booking_nights")
public class BookingNight {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "booking_id", nullable = false, updatable = false)
    private Long bookingId;

    @Column(name = "room_id", nullable = false, updatable = false)
    private Long roomId;

    @Column(name = "stay_date", nullable = false, updatable = false)
    private LocalDate stayDate;

    protected BookingNight() {}

    public BookingNight(Long bookingId, Long roomId, LocalDate stayDate) {
        this.bookingId = bookingId;
        this.roomId = roomId;
        this.stayDate = stayDate;
    }

    public Long getId() { return id; }
    public Long getBookingId() { return bookingId; }
    public Long getRoomId() { return roomId; }
    public LocalDate getStayDate() { return stayDate; }
}