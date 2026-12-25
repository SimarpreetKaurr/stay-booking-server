<div align="center">

# Stay Booking Server

**A concurrency-safe backend API for hotel and stay reservations, built with Java 21 and Spring Boot 4.2.1.**

![Java](https://img.shields.io/badge/Java-21-ED8B00?style=flat-square&logo=openjdk&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-4.2.1-6DB33F?style=flat-square&logo=springboot&logoColor=white)
![Maven](https://img.shields.io/badge/Maven-Build-C71A36?style=flat-square&logo=apachemaven&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Primary_DB-4169E1?style=flat-square&logo=postgresql&logoColor=white)
![Redis](https://img.shields.io/badge/Redis-Room_Holds_%26_Cache-DC382D?style=flat-square&logo=redis&logoColor=white)
![Flyway](https://img.shields.io/badge/Flyway-Migrations-CC0200?style=flat-square&logo=flyway&logoColor=white)
![Packaging](https://img.shields.io/badge/Packaging-JAR-334155?style=flat-square)
![Config](https://img.shields.io/badge/Config-YAML-CB171E?style=flat-square&logo=yaml&logoColor=white)

<p>
  <a href="#overview">Overview</a> &nbsp;·&nbsp;
  <a href="#architecture">Architecture</a> &nbsp;·&nbsp;
  <a href="#tech-stack">Tech Stack</a> &nbsp;·&nbsp;
  <a href="#project-structure">Project Structure</a> &nbsp;·&nbsp;
  <a href="#api-design">API Design</a> &nbsp;·&nbsp;
  <a href="#getting-started">Getting Started</a> &nbsp;·&nbsp;
  <a href="#configuration">Configuration</a> &nbsp;·&nbsp;
  <a href="#roadmap">Roadmap</a>
</p>

</div>

---

## Overview

**Stay Booking Server** (`com.stay:booking`) is a backend REST API packaged as a standalone executable JAR with embedded Apache Tomcat. Structured as a modular monolith, it focuses on preventing overlapping room-night reservations, keeping schema changes strictly versioned, and coordinating temporary checkout holds cleanly under concurrent traffic.

**Key engineering principles:**
- **Prevent double bookings at the database layer** — PostgreSQL serves as the source of truth for confirmed stays and nightly room inventory, guarding against overlapping check-in/check-out ranges.
- **Keep checkout holds fast and ephemeral** — Redis coordinates short-lived room holds and availability caching so abandoned checkouts expire automatically without bloating relational tables.
- **Versioned schema evolution** — Flyway manages every SQL migration sequentially, while Hibernate validates mappings strictly against the live schema.
- **Portable, secure runtime** — Environment-backed YAML configuration and a Spring Security filter chain allow the same JAR build to move smoothly between local development and cloud deployments.

---

## Architecture

```mermaid
flowchart LR
    Client(["Web / Mobile Client"]) --> Security["Spring Security<br/>Auth & Filter Chain"]
    Security --> Web["Spring Web (MVC)<br/>REST Controllers"]
    Web --> Services["Domain Services<br/>Modular Monolith"]
    Services --> JPA["Spring Data JPA<br/>Hibernate ORM"]
    Services --> Redis["Spring Data Redis<br/>Room Holds & Caching"]
    JPA --> PG[("PostgreSQL<br/>Source of Truth")]
    Flyway["Flyway Migration<br/>Versioned SQL"] -.->|migrates| PG
```

---

## Tech Stack

### Project Metadata

| Property | Value |
| :--- | :--- |
| **Build Tool** | Apache Maven |
| **Language** | Java 21 |
| **Framework** | Spring Boot `4.2.1` |
| **Group ID** | `com.stay` |
| **Artifact ID** | `booking` |
| **Base Package** | `com.stay.booking` |
| **Packaging** | Executable `JAR` (Embedded Tomcat) |
| **Configuration** | `YAML` (`application.yaml`) |

### Core Dependencies

| Dependency | Category | Role |
| :--- | :--- | :--- |
| **Spring Web** | Web | RESTful controllers built on Spring MVC with embedded Apache Tomcat |
| **Spring Data JPA** | SQL | Relational data access and transaction management via Hibernate / JPA |
| **Spring Security** | Security | Customizable authentication and role-based access control |
| **Spring Data Redis (Access+Driver)** | NoSQL | Thread-safe Redis client for caching, pipelining, and temporary room holds |
| **PostgreSQL Driver** | SQL | Database connectivity for PostgreSQL |
| **Flyway Migration** | SQL | Version-controlled, repeatable database schema migrations |

---

## Project Structure

```text
stay-booking-server/
├── .mvn/                         # Maven wrapper metadata
├── mvnw / mvnw.cmd               # Cross-platform Maven wrapper scripts
├── pom.xml                       # Dependencies & build configuration
└── src/
    ├── main/
    │   ├── java/com/stay/booking/
    │   │   ├── BookingApplication.java
    │   │   ├── auth/             # Authentication, roles & security rules
    │   │   ├── catalog/          # Properties, locations, room types & amenities
    │   │   ├── inventory/        # Nightly availability, date-range checks & Redis holds
    │   │   ├── booking/          # Reservation lifecycle, guests & idempotency
    │   │   └── shared/           # Global exception handling, UTC clock & helpers
    │   └── resources/
    │       ├── application.yaml  # Environment-driven configuration
    │       └── db/migration/     # Flyway SQL scripts (V1__*.sql, V2__*.sql, ...)
    └── test/
        └── java/com/stay/booking/
            └── BookingApplicationTests.java
```

---

## API Design

Planned resource-oriented REST endpoints (versioned under `/api/v1`):

| Method | Endpoint | Purpose | Key Inputs |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/stays` | Search properties by city and stay dates | `city`, `checkIn`, `checkOut`, `guests`, `roomType` |
| `GET` | `/api/v1/stays/{propertyId}/availability` | Check available rooms and nightly pricing | `checkIn`, `checkOut`, `guests` |
| `POST` | `/api/v1/holds` | Temporarily hold a room type during checkout | `propertyId`, `roomTypeId`, `checkIn`, `checkOut`, `rooms` |
| `POST` | `/api/v1/bookings` | Confirm a reservation *(requires `Idempotency-Key` header)* | `holdToken`, `guestDetails`, `paymentMethod` |
| `GET` | `/api/v1/bookings/{bookingRef}` | Retrieve reservation status and itinerary details | `bookingRef` path param |
| `POST` | `/api/v1/bookings/{bookingRef}/cancel` | Cancel an active reservation and release room nights | `reason` (optional) |

<details>
<summary><b>Sample Booking Payload (Planned Contract)</b></summary>

**Request** — `POST /api/v1/bookings` with header `Idempotency-Key: <uuid>`

```json
{
  "holdToken": "hld_8f2c4a1d",
  "propertyId": 104,
  "roomTypeId": "DELUXE_KING",
  "checkIn": "2027-01-15",
  "checkOut": "2027-01-18",
  "rooms": 1,
  "guests": [
    {
      "fullName": "Aarav Mehta",
      "email": "aarav.mehta@example.com",
      "isPrimary": true
    }
  ],
  "paymentMethod": "UPI"
}
```

**Response** — `201 Created`

```json
{
  "bookingRef": "STY-2027-90421",
  "status": "CONFIRMED",
  "propertyName": "Jaipur Courtyard Suites",
  "roomType": "DELUXE_KING",
  "checkIn": "2027-01-15",
  "checkOut": "2027-01-18",
  "nights": 3,
  "totalAmount": 13500.00,
  "currency": "INR"
}
```

</details>

---

## Getting Started

### Prerequisites

- **Java 21** (JDK)
- **PostgreSQL** (local service or Docker container)
- **Redis** (local service or Docker container)
- Bundled Maven Wrapper (`mvnw` / `mvnw.cmd`) — no global Maven install required

### 1. Clone the repository

```bash
git clone [https://github.com/SimarpreetKaurr/stay-booking-server.git](https://github.com/SimarpreetKaurr/stay-booking-server.git)
cd stay-booking-server
```

### 2. Set environment variables

Configure the datasource and Redis connection details for your environment:

<details>
<summary><b>macOS / Linux (Bash / Zsh)</b></summary>

```bash
export DB_URL=jdbc:postgresql://localhost:5432/stay_booking
export DB_USERNAME=postgres
export DB_PASSWORD=postgres
export REDIS_HOST=localhost
export REDIS_PORT=6379
```

</details>

<details>
<summary><b>Windows (PowerShell)</b></summary>

```powershell
$env:DB_URL="jdbc:postgresql://localhost:5432/stay_booking"
$env:DB_USERNAME="postgres"
$env:DB_PASSWORD="postgres"
$env:REDIS_HOST="localhost"
$env:REDIS_PORT="6379"
```

</details>

### 3. Start the application

```bash
# macOS / Linux
./mvnw spring-boot:run

# Windows (PowerShell)
.\mvnw.cmd spring-boot:run
```

### 4. Build and run the executable JAR

```bash
# Package the application
./mvnw clean package -DskipTests

# Run standalone JAR
java -Duser.timezone=UTC -jar target/booking-0.0.1-SNAPSHOT.jar
```

> [!TIP]
> Running with `-Duser.timezone=UTC` keeps timestamp handling consistent across environments and prevents legacy JVM timezone names (such as `Asia/Calcutta` on some Windows setups) from being rejected during the PostgreSQL connection handshake.

---

## Configuration

Baseline `src/main/resources/application.yaml` for this service:

```yaml
spring:
  application:
    name: stay-booking-server
  datasource:
    url: ${DB_URL:jdbc:postgresql://localhost:5432/stay_booking}
    username: ${DB_USERNAME:postgres}
    password: ${DB_PASSWORD:postgres}
  jpa:
    open-in-view: false
    hibernate:
      ddl-auto: validate
    properties:
      hibernate:
        jdbc:
          time_zone: UTC
  flyway:
    enabled: true
    locations: classpath:db/migration
  data:
    redis:
      host: ${REDIS_HOST:localhost}
      port: ${REDIS_PORT:6379}
      timeout: 2s

server:
  port: ${SERVER_PORT:8080}
```

> [!NOTE]
> Spring Boot 4 uses modular auto-configuration. Make sure `flyway-database-postgresql` is declared alongside the Flyway starter in `pom.xml` so migrations execute automatically against PostgreSQL on startup.

---

## Testing & Verification

```bash
# macOS / Linux
./mvnw test

# Windows (PowerShell)
.\mvnw.cmd test "-DargLine=-Duser.timezone=UTC"
```

---

## Roadmap

| Stage | Milestone | Status |
| :--- | :--- | :--- |
| **Phase 0** | Spring Boot `4.2.1` project scaffold (`com.stay:booking`), Java 21, YAML config & core dependencies | Ready |
| **Phase 1** | Flyway schema migrations, nightly room inventory, Redis TTL holds & idempotent booking confirmation | Planned |
| **Phase 2** | Property search, date-range availability queries & Spring Security authentication (Guest / Host roles) | Planned |
| **Phase 3** | Reservation lookup, cancellations, inventory release & reliable async notifications | Planned |
| **Phase 4** | Integration tests, GitHub Actions CI, `Dockerfile` packaging & load-testing benchmarks | Planned |

---

<div align="center">

Maintained by [@SimarpreetKaurr](https://github.com/SimarpreetKaurr) · [Repository](https://github.com/SimarpreetKaurr/stay-booking-server)

</div>
