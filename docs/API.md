# Aurelia backend API quick reference

Run the stack first with `docker compose up --build -d`. The browser-facing base URL is `http://localhost:8080`.

## Register

```powershell
$body = @{ name='Demo Guest'; email='demo@example.com'; password='Example-Password-123'; phone='+447700900123' } | ConvertTo-Json
$result = Invoke-RestMethod -Method Post -Uri http://localhost:8080/api/users/register -ContentType 'application/json' -Body $body
$token = $result.token
```

Passwords must contain at least 8 characters. Passwords are stored as salted scrypt hashes. Registration returns a signed bearer token.

## Login and current user

```powershell
$body = @{ email='demo@example.com'; password='Example-Password-123' } | ConvertTo-Json
$result = Invoke-RestMethod -Method Post -Uri http://localhost:8080/api/users/login -ContentType 'application/json' -Body $body
$token = $result.token
Invoke-RestMethod -Uri http://localhost:8080/api/users/me -Headers @{ Authorization="Bearer $token" }
```

## Room catalogue and availability

```powershell
Invoke-RestMethod -Uri http://localhost:8080/api/hotels/rooms
Invoke-RestMethod -Uri 'http://localhost:8080/api/hotels/availability?room=standard&checkin=2027-02-01&checkout=2027-02-03'
```

The hotel service requests date-specific availability from the booking service. The booking service enforces inventory again when a reservation is created, so the availability display is not treated as a reservation lock.

## Create and list bookings

```powershell
$body = @{ room='standard'; checkin='2027-02-01'; checkout='2027-02-03'; guests=2; requests='Late arrival' } | ConvertTo-Json
$created = Invoke-RestMethod -Method Post -Uri http://localhost:8080/api/bookings -ContentType 'application/json' -Headers @{ Authorization="Bearer $token" } -Body $body
$created.booking
Invoke-RestMethod -Uri http://localhost:8080/api/bookings -Headers @{ Authorization="Bearer $token" }
```

## Update and cancel

```powershell
$id = $created.booking.id
$body = @{ guests=1; checkin='2027-02-02'; checkout='2027-02-04' } | ConvertTo-Json
Invoke-RestMethod -Method Put -Uri "http://localhost:8080/api/bookings/$id" -ContentType 'application/json' -Headers @{ Authorization="Bearer $token" } -Body $body
Invoke-RestMethod -Method Delete -Uri "http://localhost:8080/api/bookings/$id" -Headers @{ Authorization="Bearer $token" }
```

A guest can only list, edit or cancel bookings belonging to their authenticated user ID. Cancelled reservations remain as records with `status: Cancelled` and release room inventory.
