# Track-tjek (live) — 1. december 2026

## 1. #track-noter (`GET /api/hoved?status=alle&limit=500&q=%23track`)
Kaldet returnerede **HTTP 401** med svaret `{"error":"Forkert eller manglende nøgle"}`.
API'et er privat og kræver `Authorization: Bearer <nøgle>` (samme nøgle som worker-secret
`KONTAKT_NOEGLE`, jf. `hoved-auto/soeg-events.sh`). Nøglen ligger i `~/.config/hoved/noegle`
på Thomas's Mac og findes ikke i denne cloud-session, så noterne kunne ikke tælles eller listes.

## 2. Morgen-endpoint (`GET /api/hoved/morgen`)
Samme resultat: **HTTP 401**, `{"error":"Forkert eller manglende nøgle"}`.
Endpointet svarer altså (worker'en kører og håndhæver auth), men strukturen kunne ikke
beskrives uden nøgle.

## 3. paperhead.app
`https://paperhead.app/` svarer **HTTP 200** — siden er oppe.

## Konklusion
Lander der friske #track-noter? **Kan ikke afgøres** — API'et afviser kaldene med 401
(manglende nøgle), så seneste note-dato er ukendt. Selve API'et og paperhead.app er online.
Næste live-tjek kræver at nøglen gøres tilgængelig for cloud-sessionen (fx som network secret
på miljøet) eller at tjekket køres fra Mac'en, hvor nøglefilen findes.
