# Track-tjek (live, med nøgle) — 1. december 2026

## 1. #track-noter (`GET /api/hoved?status=alle&limit=500&q=%23track`)
Kaldet lykkedes nu med nøgle: **HTTP 200**, men svaret er en **tom liste** (`[]`) —
der findes **0 noter med #track**. Et tjek af hele note-basen (165 noter i alt, uden
q-filter) bekræfter det: ingen note indeholder "track" i nogen form (tekst, tags el. titel).

Der lander altså noter generelt — **14 noter de seneste 7 dage** — men ingen af dem
bruger #track. De 8 nyeste noter i systemet:

| id | oprettet | kilde | tekst (≤60 tegn) |
|---|---|---|---|
| 177 | 2026-11-30 00:16:45 | claude | Hoved: Påmindelser-levering fejler i headless kør hoved — Re |
| 176 | 2026-11-29 19:11:45 | bog | Lyskæde op #eftermiddag #opgave |
| 175 | 2026-11-29 19:08:57 | bog | Mail til Martin ang pony clamps #morgen |
| 174 | 2026-11-29 19:08:17 | bog | køb Oskar chilli soves fra "We Feast" (gave, jul 2026) |
| 173 | 2026-11-29 19:08:12 | bog | køb Oskar chilli soves fra "We Feast" (gave, jul 2026) |
| 170 | 2026-11-28 07:48:33 | bog | microfiber klud til visir. #t700 #slåop |
| 169 | 2026-11-27 17:52:52 | bog | Skrue på for gulvvarme #morgen |
| 168 | 2026-11-25 04:45:03 | bog | Armbøjninger #aften |

Mest brugte tags: #morgen (23), #opgave (14), #gave2026 (4), #nu (3), #kalender (3).

## 2. Morgen-endpoint (`GET /api/hoved/morgen`)
Virker: **HTTP 200**. Struktur: et objekt med felterne `dato`, `liste` ("morgen"),
`tag` ("#morgen"), `antal` og `punkter`. I dag **2 punkter**; hvert punkt har felterne
`id`, `titel`, `tekst`, `tags`, `kategori`, `projekt`, `handling`, `prioritet`,
`deadline`, `oprettet`, `oprettet_dato`. (Dagens punkter: "Skriv mail til Martin om
pony clamps" og "Køb Ikea reol".)

## 3. paperhead.app
`https://paperhead.app/` svarer **HTTP 200** — siden er oppe.

## Konklusion
Lander der friske #track-noter? **Nej** — API og nøgle virker, noter lander generelt
(seneste note: 2026-11-30 00:16:45), men ingen note har nogensinde fået tagget #track.
Hvis #track-sporet skal bruges, skal noterne tagges med det (eller tjekket rettes til
det tag der faktisk bruges, fx #morgen eller #opgave).
