# Elenest Resort Mobile Reservation System

A Flutter and Dart Android mobile application that converts the **Elenest Event Center** web-based resort reservation system into a native mobile experience. The app preserves the website's pink-and-green branding while optimizing navigation and forms for mobile devices.

## Features

### Customer Module
- User Login and Registration
- Home Dashboard with hero section and quick access
- Resort Information (About)
- Room Listings and Details
- Activities Page
- Reservation Booking Form with availability check
- Booking Calendar
- Booking History
- Reviews and Ratings
- Contact Information
- FAQ and Policies
- User Profile Management

### Staff Module
- Admin Dashboard
- Manager Dashboard
- Receptionist Dashboard
- Reservation Management (confirm, check-in, check-out, cancel)
- Customer Management with search
- Reports and Analytics

## Tech Stack

| Layer | Technology |
|-------|------------|
| Framework | Flutter 3.x |
| Language | Dart 3.x |
| UI | Material Design 3 |
| State Management | Provider |
| Navigation | go_router |
| HTTP | http package |
| Calendar | table_calendar |
| Fonts | google_fonts (Playfair Display + Poppins) |

## Project Structure

```
lib/
├── main.dart                          # App entry point
├── app.dart                           # Root widget + providers
├── core/
│   ├── constants/                     # App & API constants
│   ├── theme/                         # Colors, typography, ThemeData
│   ├── router/                        # go_router routes
│   ├── network/                       # ApiClient, exceptions
│   └── utils/                         # Validators, date formatters
├── data/
│   ├── models/                        # User, Room, Reservation, Review, etc.
│   ├── services/                      # API + demo data services
│   └── repositories/                  # Data access abstraction
└── presentation/
    ├── providers/                     # AuthProvider, BookingProvider
    ├── widgets/                       # Reusable UI components
    └── screens/                       # Feature screens
        ├── auth/
        ├── home/
        ├── about/
        ├── rooms/
        ├── activities/
        ├── booking/
        ├── reviews/
        ├── contact/
        ├── faq/
        ├── policies/
        ├── profile/
        └── staff/
            ├── admin/
            ├── manager/
            ├── receptionist/
            └── shared/
```

## Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  provider: ^6.1.2          # State management
  go_router: ^14.8.1        # Declarative navigation
  http: ^1.3.0              # REST API calls
  intl: ^0.20.2             # Date/number formatting
  google_fonts: ^6.2.1      # Brand typography
  table_calendar: ^3.2.0    # Booking calendar
  shared_preferences: ^2.5.3 # Auth token storage
```

## Navigation Flow

```
Splash (2s)
    └── Home
         ├── About
         ├── Rooms → Room Detail → Reservation
         ├── Activities
         ├── Reservation → (login required) → Booking History
         ├── Booking Calendar
         ├── Booking History
         ├── Reviews
         ├── Contact
         ├── FAQ
         ├── Policies
         ├── Login → Staff Dashboard (role-based) or Home (guest)
         ├── Register → Home
         └── Profile (authenticated)

Staff (after login):
    Admin Dashboard
        ├── Reservation Management
        ├── Customer Management
        └── Reports

    Manager Dashboard
        ├── Reservation Management
        ├── Customer Management
        ├── Reports
        └── Rooms

    Receptionist Dashboard
        ├── Today's Arrivals
        ├── Reservation Management
        ├── Customer Lookup
        └── New Walk-in Booking
```

## UI Wireframe Descriptions

### Login Screen
- Pink app bar with "Elenest Event Center" logo text
- Light green banner: "Welcome back" + subtitle
- White card with pink border glow and flower accent
- Email and password fields with visibility toggle
- Pink pill "Sign in" button
- Link to Register screen

### Home Screen
- Pink app bar with hamburger menu and profile icon
- Full-width hero image with gradient overlay
- Location label, "Elenest RESORT" heading, tagline
- "Read More" and "Contact Us" CTA buttons
- 2×2 quick-access grid (Rooms, Activities, Book, Reviews)
- Auth prompt card with Register/Login or Book Now/My Bookings

### Reservation Screen
- Green banner: "Reserve Your Stay"
- Dark charcoal booking panel (matches website)
- Check-in / Check-out date pickers
- Adults / Children counters
- "CHECK AVAILABILITY" pink button
- Room selection list after availability confirmed
- Booking summary + "Confirm Reservation"

### Staff Dashboards
- Role-specific header (Admin = pink gradient, Manager = green, Receptionist = check-in focus)
- 2×3 stats grid (reservations, revenue, occupancy, etc.)
- Action tiles linking to management screens

## Demo Accounts

| Role | Email | Password |
|------|-------|----------|
| Guest | guest@elenest.com | guest123 |
| Admin | admin@elenest.com | admin123 |
| Manager | manager@elenest.com | manager123 |
| Receptionist | reception@elenest.com | reception123 |

## API Integration

Services in `lib/data/services/` call `ApiClient` against `https://api.elenestresort.com/v1`. When the API is unreachable, the app falls back to built-in demo data so you can develop and demo offline.

To connect your backend:
1. Update `ApiConstants.baseUrl` in `lib/core/constants/api_constants.dart`
2. Ensure your API returns JSON matching the model `fromJson` shapes
3. Auth endpoints should return `{ "token": "...", "user": { ... } }`

## Getting Started

```bash
cd elenest_resort
flutter pub get
flutter run
```

### Build APK

```bash
flutter build apk --release
```

## Brand Colors

| Color | Hex | Usage |
|-------|-----|-------|
| Primary Pink | `#D84373` | App bar, buttons, accents |
| Accent Green | `#4CAF50` | Headings, banners |
| Dark Background | `#22222B` | Booking form panel |
| Cream Background | `#FFF8F6` | Scaffold background |
| Banner Green | `#E8F5E9` | Section banners |

## Architecture

The project follows **Clean Architecture** principles:

- **Presentation** — Screens, widgets, providers (UI + state)
- **Data** — Models, services, repositories (data access)
- **Core** — Shared utilities, theme, routing, networking

Repositories abstract services so you can swap API implementations or add local caching without changing UI code.

## License

Private project for Elenest Resort / Elenest Event Center.
