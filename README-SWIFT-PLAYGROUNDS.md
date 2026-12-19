# Česká osmisměrka – nativní Swift Playgrounds prototyp

Nativní SwiftUI klient pro iPad a iPhone. Projekt je veden na samostatné vývojové větvi; produkční web ani větev `main` se tím nemění.

## Obsah prototypu

- SwiftUI aplikace pro iPad i iPhone, na výšku i na šířku.
- Katalog převzatý z webového projektu: 7 oblastí, 48 úrovní a 384 slov.
- Mřížka 10 × 10, osm směrů, česká diakritika.
- Ovládání tahem prstu i Apple Pencilem.
- Lokální ukládání postupu oddělené podle uživatelského ID.
- Supabase Auth a REST/RPC volání přes systémový `URLSession`; projekt nemá externí Swift Package závislosti.
- Sdílené RPC kontrakty `save_game_session` a `submit_level_result`.
- JSON herního stavu odpovídající webu: `board`, `found`, `mistakes`, `lines`, `levelId`, `updatedAt`.
- E-mailové OTP přihlášení bez veřejného vytváření účtů a anonymní hostovské přihlášení.
- E-mailové pole má explicitní focus/accessibility nastavení a vlastní validaci.
- Turnstile HTML je vložené přímo do aplikace; aplikace už nenačítá neexistující `native-captcha.html` z GitHub Pages.
- Katalog je vložený do Swift zdrojového souboru, aby načítání nebylo závislé na resource bundle accessor.

## Otevření na iPadu

1. Otevři vývojovou větev repozitáře na GitHubu.
2. Zvol **Code → Download ZIP** a rozbal ZIP v aplikaci Soubory.
3. Otevři složku `CeskaOsm ismerka.swiftpm` ve Swift Playgrounds.
4. Spusť aplikaci tlačítkem Run.

Projekt nevyžaduje stahování externích Swift balíčků.

## Sdílený backend

- Supabase URL: `https://ntibfmvdvimrrkwtazmx.supabase.co`.
- V aplikaci je pouze veřejný publishable key; nikdy se nepoužívá service-role/secret key.
- E-mailové OTP předává Turnstile token a zakazuje vytváření nového účtu.
- Hostovský účet používá Supabase Anonymous Auth.
- Access token se obnovuje pomocí uloženého refresh tokenu.
- Cloudové ukládání a načítání používá stejné RPC/tabulku jako web.

## Co ještě vyžaduje ověření na zařízení

- Projekt zde nelze sestavit proti iPadOS SDK ani spustit v runtime Swift Playgrounds. Úspěšný build proto zatím není potvrzen.
- Turnstile je nyní načítán z HTML vloženého v aplikaci s `michapoko.github.io` jako base URL, aby se odstranila závislost na neexistující GitHub Pages stránce. Je nutné ověřit na iPadu, že Cloudflare přijme token z WKWebView a že Supabase ověření projde.
- Přihlášení, obnova tokenu, RLS a cloudová synchronizace musí projít end-to-end testem na skutečném zařízení.
- Při přihlášení existujícího účtu z anonymní relace se zatím automaticky nepřevádí guest data do účtu. To je samostatná migrační funkce, kterou je nutné doplnit podle webového toku.
- Nativní obrazovka výběru úrovní je zatím seznam, nikoli původní grafická mapa webové hry.
