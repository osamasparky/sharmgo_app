# Sharm GO — Mobile API List

Generated from the website's own router (`php artisan route:list --path=api`) and live responses from the local copy of the site (2026-12-07).

- **Base URL**: `https://staging.sharmgo.com/api` (staging) — local dev: `http://127.0.0.1:8000/api`
- **Auth**: Laravel Sanctum bearer token → header `Authorization: Bearer <access_token>`. 🔒 = token required.
- **Language**: send `Accept-Language: ar|en` (the site is Arabic-first, RTL).
- **Currency**: prices are strings in the site's main currency (`usd`).
- **Envelope**: success → `{ ..., "status": 1 }`; error → `{ "status": 0, "message": "...", "errors": {...}, "code": "..." }`.
- **List envelope**: `{ "total", "total_pages", "data": [...], "status": 1 }`, paging with `?page=N&limit=N`.

## Service types (`{type}`)

`hotel` · `space` (serviced apartments) · `car` · `event` · `museum` · `tour` · `flight` · `boat` · `visa` · `product`

| App section (design) | `{type}` |
|---|---|
| الرحلات / Tours, Experience | `tour` |
| الفنادق / Hotels | `hotel` |
| الشقق الفندقية / Apartments | `space` |
| المراكب / Boats | `boat` |
| السيارات / Cars & transfers | `car` |
| الفعاليات / Events | `event` |
| المتاحف / Museums | `museum` |
| الطيران / Flights | `flight` |
| التأشيرات / Visa | `visa` |
| المتجر / Shop | `product` |
| المرشدين / Guides | separate `guide/*` endpoints |

---

## 1. Auth

| Method | Endpoint | Body / Notes |
|---|---|---|
| POST | `/auth/login` | `email`, `password`, `device_name` (+ `two_factor_code` or `recovery_code` when asked). Returns `access_token`, `refresh_token`, `user`. Error `code`: `invalid_credentials`, `account_inactive`, `account_not_allowed` (vendors/guides/admins can't use the app), `email_not_verified`, `two_factor_required`, `invalid_two_factor_code` |
| POST | `/auth/register` | `first_name`, `last_name`, `email`, `password` (min 8), `term` |
| POST | `/auth/refresh` | `refresh_token` |
| GET 🔒 | `/auth/me` | Current user (`avatar_url` when set) |
| POST 🔒 | `/auth/me` | Update: `first_name`, `last_name`, `phone`, `gender`, `address`, `address2`, `city`, `state`, `country`, `zip_code` |
| POST 🔒 | `/auth/change-password` | `current_password`, `new_password` (min 8) → `code: need_relogin` |
| POST 🔒 | `/auth/logout` | |
| POST | `/forgot-password` | `email` |
| POST | `/reset-password` | `email`, `token`, `password`, `password_confirmation` |
| POST | `/auth/email/verify` | `id`, `hash`, `expires`, `signature` (from the email link) |
| POST | `/auth/email/resend` | `email` |
| POST | `/v1/auth/phone/otp/send` | Phone OTP |
| POST | `/v1/auth/phone/login` | Phone + OTP login |
| POST | `/v1/auth/phone/register` | Phone + OTP register |
| GET 🔒 | `/user` | Raw user |
| POST 🔒 | `/user/permanently_delete` | Delete account |

## 2. Config & discovery

| Method | Endpoint | Notes |
|---|---|---|
| GET | `/configs` | `languages`, `booking_types` (name + icon per type), `is_enable_guest_checkout`, `service_search_forms` |
| GET | `/configs/countries` | Country list |
| GET | `/services` | Cross-service search (`total`, `data`) |
| GET | `/locations` | Cities/areas: `{id, title, image, content}` (خليج نعمة، نبق، دهب…) |
| GET | `/location/{id}` | One location |
| GET | `/home-page` | ⚠️ Returns empty (`{data:{id:null}}`): the site home is a custom page, so the app builds its home from `{type}/search` calls |
| GET | `/news`, `/news/category`, `/news/{id}` | Blog / news |

## 3. Services (all `{type}`)

| Method | Endpoint | Notes |
|---|---|---|
| GET | `/{type}/search` | Paged list. Filters: `location_id`, `start`, `end`, `price_range`, `terms[]`, `review_score[]`, `orderby`, `page`, `limit` |
| GET | `/{type}/filters` | Filter definitions (price range, attributes…) |
| GET | `/{type}/form-search` | Search form fields |
| GET | `/{type}/detail/{id}` | Full detail |
| GET | `/{type}/availability/{id}` | Calendar / availability (`start`, `end`) |
| GET | `/boat/availability-booking/{id}` | Boat slot availability |
| POST 🔒 | `/{type}/write-review/{id}` | Write a review |

**Common item fields (search):** `id, object_model, title, price, sale_price, discount_percent, image, content, location{id,name}, is_featured, is_wishlist, review_score{score_total,total_review,review_text}`

**Extra per type (search item):**
- tour: `duration`
- hotel: — (detail adds `star_rate, check_in_time, check_out_time, policy[]`)
- space: `max_guests, bed, bathroom, square`
- car: `passenger, gear, baggage, door`
- boat: `max_guest, cabin, length, speed`
- event / museum: `duration, start_time`
- flight: `code, airport_form{id,name}` *(sic)*, `airport_to, airline{id,name}, departure_time, arrival_time, duration`

**Common detail fields:** `address, map_lat, map_lng, map_zoom, banner_image, gallery[], video, review_score{score_total,score_text,total_review,rate_score}, review_lists (paged), related[], terms{…}, booking_fee, enable_extra_price, extra_price, faqs`

**Extra per type (detail):**
- tour: `category, min_people, max_people, include, exclude, itinerary, person_types[{name,desc,min,max,price}], discount_by_people, open_hours`
- hotel: `star_rate, check_in_time, check_out_time, policy[{title,content}]` (rooms come from `availability`)
- space: `max_guests, bed, bathroom, square, allow_children, allow_infant, discount_by_days`
- car: `passenger, gear, baggage, door, number, discount_by_days, trip_routes`
- boat: `max_guest, cabin, length, speed, price_per_hour, price_per_day, cancel_policy, terms_information, min_day_before_booking`
- event: `duration, start_time, ticket_types[{code,name,price,number}]`
- museum: `duration, start_time, ticket_types[], booking_type, has_guide, guide_required, available_guides`
- flight: `departure/arrival_*_html, flight_seat[], airline, can_book, booking_passengers`
- visa: base fields only

## 4. Guides

| Method | Endpoint | Notes |
|---|---|---|
| GET | `/guide/search` | `{id, uuid, name, avatar_url, city, guide_type, tour_type, is_available, free_consultation, has_discount, price_per_hour, display_price_per_hour, languages[], museums_count, detail_url}` |
| GET | `/guide/filters` | `price_range`, `languages`, `tour_category`, `tour_location`, `attributes` |
| GET | `/guide/detail/{id}` | Guide profile |
| GET | `/guide/detail/{id}/museums` | Museums the guide covers |

## 5. Booking → unified cart → checkout

`addToCart` builds a draft booking **and puts it in the shared cart** (same as the website's "ابدأ سلة رحلتك"). You pay for the whole cart at once.

| Method | Endpoint | Body / Notes |
|---|---|---|
| POST 🔒 | `/booking/addToCart` | `service_id`, `service_type` + per-type fields below |
| POST 🔒 | `/booking/addEnquiry` | Enquiry instead of booking |
| GET 🔒 | `/cart` | `{items[], count, subtotal, coupon_code, coupon_message, discount, total, needs_address}` (`?coupon_code=` to preview) |
| POST 🔒 | `/cart/update` | Change item |
| POST 🔒 | `/cart/remove` | Remove item |
| POST 🔒 | `/cart/coupon/apply` | `coupon_code` |
| GET 🔒 | `/gateways` | Payment methods available |
| POST 🔒 | `/cart/checkout` | `first_name, last_name, email, phone, address` (required when `needs_address`), `note`, `payment_gateway`, `coupon_code` |
| GET 🔒 | `/my-orders` | Cart orders history |
| GET 🔒 | `/cart-order/{code}` | One order |
| POST 🔒 | `/cart-order/{code}/cancel` | |
| POST 🔒 | `/cart-order/{code}/pay-again` | |
| GET | `/booking/{code}` | Booking detail |
| GET 🔒 | `/booking/{code}/checkout` · `/check-status` | Single-booking flow (legacy) |
| POST 🔒 | `/booking/doCheckout` | Single-booking checkout (legacy) |
| GET | `/booking/{code}/thankyou` | |
| GET 🔒 / GET | `/booking/confirm/{gateway}` · `/booking/cancel/{gateway}` | Gateway return URLs |

**addToCart fields per type:**

| type | Required | Optional |
|---|---|---|
| hotel | `start_date`, `end_date` (Y-m-d), `adults`, `children`, `rooms[]` | `extra_price[]` |
| space | `start_date`, `end_date`, `adults`, `children` | `extra_price[]` |
| tour | `start_date`, `guests` | `person_types[]`, `extra_price[]` |
| car | `start_date`, `end_date`, `number` | `extra_price[]` |
| event | `start_date`, `ticket_types[]` | `extra_price[]` |
| museum | `start_date`, `ticket_types[]` | `extra_price[]`, guide fields |
| boat | `start_date` | `start_time`, `hour` / `day`, `number`, `extra_price[]` |
| flight | `flight_seat[]` | |
| visa | (VisaService) | |

## 6. User area 🔒

| Method | Endpoint | Notes |
|---|---|---|
| GET | `/user/booking-history` | My bookings |
| GET | `/user/ticket` | My tickets |
| GET | `/user/ticket/qr-image/{ticket_id}` | Ticket QR image |
| GET | `/user/booking/ticket` | Tickets (vendor side) |
| POST | `/user/booking/ticket/scan/{booking_id}/{ticket_id}` | Scan ticket (vendor) |
| GET | `/user/qr-code` | User QR |
| GET | `/user/wishlist` | Favourites |
| POST / DELETE | `/user/wishlist/{object_model}/{object_id}` | Add / remove one |
| DELETE | `/user/wishlist` | Clear all |
| POST | `/media/store` | Upload (avatar) |

## 7. Other (not for the customer app)

- `api-admin/*/getForSelect2` — admin selects.
- `chatify/api/*` — in-site chat (contacts, fetch/send messages, seen, favourites). Could power in-app chat with guides later.

## Gaps vs the mobile designs

| Design needs | API status |
|---|---|
| Home sections (featured, offers, stories) | `/home-page` empty → build from `{type}/search` (`is_featured`, `orderby`) |
| "Plan your trip" multi-service cart | ✅ `/booking/addToCart` + `/cart` |
| Hotel rooms list on detail | via `/hotel/availability/{id}` |
| Trip ideas / stories | `/news` (currently empty on staging) |
| Wallet / points | ❌ no endpoint |
| Notifications list | ❌ no endpoint |
