# Changelog

## 1.0.0-octowow.3 (OctoWoW Forever client)

- Estimated drain: each fully absorbed hit lowers the curve by the size of a recent hit taken without shield. The client keeps those amounts secret, so they go straight to status bars and no remaining number can be shown.
- A hit that reaches health, or your own new cast, fills the curve again. `/efshield estimate off` keeps it full.
- Checked in game: the curve goes down on each absorbed hit.

## 1.0.0-octowow.2 (OctoWoW Forever client)

- Fix, seen in game with 1.0.0-octowow.1: oversized red bars and no number. The drawing hung on the client's aura slot was never fully built.
- Everything in an aura slot is now built once. The number comes from one slot per rank, so it also shows for another priest's shield.
- The duration line is the client's own again; the 30 s cast timer only remains for a client without aura slots.
- Not yet checked in game.

## 1.0.0-octowow.1 (OctoWoW Forever client)

- New default source `octo`: full curve while the shield buff is up, capacity of the cast rank, 30 s timer from your cast. No remaining amount, which OctoWoW does not send.
- `source native` keeps the original behaviour. New `diag` command and `max auto`.
- Cast tracking also accepts a bare recipient name, a missing realm and a success event carrying a different cast GUID.
- Not tested in game.

## 1.0.0 — Priest Shield Forever

First stable release for WoW: Forever 1.60.1. Consolidates the rounded mirrored bars, yellow outlined absorption numbers, native shield-duration line, optional 15-second Weakened Soul estimate, visual settings, symmetric placement, both-bar preview and complete visual reset. English and Spanish supported; other classes inactive. Existing EscudoForever folder, character settings and commands are preserved.

Primera versión estable para WoW: Forever 1.60.1. Incluye barras redondeadas en espejo, cifras amarillas con contorno, duración nativa del escudo, estimación opcional de 15 segundos de Alma debilitada, ajustes visuales, colocación simétrica, vista previa de ambas barras y restablecimiento visual completo. Español e inglés; otras clases inactivas. Se conservan carpeta EscudoForever, ajustes por personaje y comandos.

Numbers remain total absorption and the captured maximum is an initial observation. Weakened Soul is an estimate, not an actual debuff reading. / Las cifras siguen siendo absorción total y el máximo es una observación inicial. Alma debilitada es una estimación, no una lectura del perjuicio real.

## 0.6.0-dev.6 — local development / desarrollo local

- Match absorption numbers to the shield's bright yellow, with a stronger dark outline and a subtle downward shadow.
- Preserve native font support, saved text size and mirrored footer alignment in Spanish and English. Local only.

Cifras de absorción del mismo amarillo brillante que la barra, con contorno oscuro más definido y sombra inferior discreta. Se conservan tamaño guardado, fuente nativa y alineación de ambas curvas. Sin cambios en CurseForge.

## 0.6.0-dev.5 — local development / desarrollo local

- Disable pixel snapping on both duration lines. Update the preview and optional Weakened Soul estimate every rendered frame instead of every 0.2 seconds; keep real shield duration managed by the client.
- Preserve absorption numbers and center them, with YOU/ALLY, beneath each curve's bottom segment at every width. No numeric seconds countdown is drawn.
- Keep Spanish and English support and existing settings. Local only; no CurseForge changes.

Movimiento de las líneas de tiempo sin ajuste a píxeles enteros; vista previa y estimación opcional actualizadas en cada fotograma. La duración real sigue en manos del cliente. Se conservan las cifras de absorción, alineadas junto a sus etiquetas con el pie de cada curva. Sin segundos numéricos y sin modificar CurseForge.

## 0.6.0-dev.4 — local development / desarrollo local

- Refine the original rectangle artwork with fully rounded ends, softened contours, stronger curvature and thicker duration lines.
- Use a 48 × 180 default canvas so the rounded geometry remains visible at actual game size. Upgrade only the previous 34 × 132 default pair once; keep custom dimensions, positions and tracking preferences.
- Keep native absorption, real shield duration, the optional Weakened Soul estimate and both languages unchanged. Local only.

Mejora el acabado de las texturas originales: extremos redondeados, contorno suavizado, curva más marcada y líneas de tiempo más gruesas. Tamaño por defecto 48 × 180, con actualización única del anterior tamaño por defecto. Se conservan los ajustes personalizados y el seguimiento. Sin publicar en CurseForge.

## 0.6.0-dev.3 — local development / desarrollo local

- Original mirrored rounded-rectangle textures, bright yellow with the existing red bottom quarter.
- Replace numeric shield seconds with a pale outer line driven by the native aura duration bar, including in combat. Keep preview separate from real aura data.
- Add an optional purple inner line: a 15-second Weakened Soul estimate from your successful shield casts with an identified recipient. Off by default, clearly labelled as estimated in Spanish and English; it does not read the actual debuff or detect other priests' casts or duration changes.
- Keep the estimate independent of remaining absorption, with session-only records and a per-character setting. Reset bars preserves the option; the full reset disables it.
- Preserve existing positions, sizes and absorption references. No change to the CurseForge release or public description.

Texturas propias de rectángulos redondeados en espejo. La línea exterior clara sustituye los segundos y representa la duración nativa del escudo. La línea interior violeta opcional estima 15 segundos de Alma debilitada desde tus escudos confirmados con destinatario identificado, sin leer el perjuicio real. Menú y avisos en español e inglés, opción desactivada por defecto. Conserva los ajustes existentes. Desarrollo local sin publicar.

## 0.6.0-dev.2 — local development / desarrollo local

- Reset bars now restores width, height, opacity, text size, distance from center and vertical position, preserving lock state and absorption references.
- Updated Spanish and English confirmation text. Local build only.
- Replace timer aura queries after a confirmed `GetAuraDuration` failure in combat. A `CustomAuraContainerTemplate` slot now selects Power Word: Shield using the shared rank IDs; the client manages its native countdown through `AddAuraSlot` and `SetDurationCooldown`.
- Remove Lua aura, GUID and duration queries from the timer. Do not estimate duration from a cast. Keep the preview on a separate cooldown widget.
- Observed the real countdown in the Spanish client at 24 seconds outside combat and at 23 then 21 seconds during real combat, matching the native buff display at 21 seconds while absorption fell from 258 to 105. Both preview countdowns were observed at 10 seconds.
- The user confirmed entering combat with an active shield and casting a fresh shield during combat: the countdown stayed visible and restarted for the new shield. New live ally and English-client checks of this timer implementation remain pending.

«Restablecer barras» recupera todos los ajustes visuales y posiciones iniciales, conservando bloqueo y referencias. Tras confirmar un error de `GetAuraDuration` en combate, el contador pasa a un slot nativo filtrado por los IDs compartidos de los rangos de escudo. El cliente gestiona su duración, sin consultas Lua de aura, GUID o duración ni estimaciones desde el lanzamiento. La vista previa usa otro contador. Se ha observado el contador real en español fuera de combate en 24 segundos y durante un combate real en 23 y 21 segundos, coincidiendo con el bufo nativo en 21 mientras la absorción bajaba de 258 a 105. Ambas vistas previas se han observado en 10 segundos. El usuario confirmó que el contador permanece visible al entrar en combate con escudo activo y se reinicia al lanzar otro dentro del combate. Pendientes: nuevas pruebas reales de esta implementación con un aliado y en un cliente inglés. Versión local, sin cambios en CurseForge.

## 0.6.0-dev.1 — local development / desarrollo local

- Add visual settings for bar width, height, opacity and text size, saved per character.
- Add symmetric distance and vertical-position controls. Opening the panel preserves existing positions; independent dragging remains available.
- Preview both bars and their countdowns for 15 seconds, including when solo. Stop the preview manually, on expiry or when combat starts.
- Preserve absorption references, native aura duration, lock state and existing appearance on upgrade. Disable editing in combat.
- Include Spanish and English interface text. This development build has not been submitted to CurseForge.

Añade ajustes de ancho, alto, opacidad y tamaño del texto, colocación simétrica y vista previa de ambas barras estando solo. Conserva posiciones y apariencia al actualizar y al abrir el menú. Los controles se bloquean en combate. Versión local, sin publicar en CurseForge.

The user confirmed live ally tracking, the combat countdown, the English client, and installation/update on 15 November 2026. This closes those earlier beta validation items; validation of this new interface is recorded separately in `tests/VALIDATION.md` in the development workspace.

El usuario confirmó el 15/11/2026 las pruebas de aliado real, contador en combate, cliente inglés e instalación/actualización. Quedan cerradas esas comprobaciones anteriores; la validación de esta interfaz nueva se registra por separado en el proyecto.

## 0.5.0-beta.3

- Add a white native countdown below each bar for the remaining Power Word: Shield buff duration, independent of absorption references.
- Keep the countdown attached to its bar, including movement, absorption visibility and the ally group requirement. Use the client's duration object without arithmetic on protected time values.
- Include the timer in the 15-second preview. Unknown or unavailable aura durations stay blank; no fixed shield duration is assumed.
- Add a "Reset bars" settings button to restore both starting positions out of combat, preserving sizes, lock state and absorption references. The existing full reset command remains separate.
- Include Spanish and English labels and commands. No spell cooldown or Weakened Soul tracker is included.

Añade una cuenta atrás blanca de la duración restante del bufo bajo cada barra. Utiliza la duración nativa del cliente; si no hay datos válidos, se oculta. Incluye «Restablecer barras» para recuperar ambas posiciones iniciales fuera de combate sin cambiar tamaños ni referencias. Textos y comandos disponibles en español e inglés.

Beta validation: automated checks cover esES, esMX, enUS and enGB. The player countdown and position reset were verified outside combat in the Spanish client. Live combat countdown, ally and English-client checks remain pending.

Validación beta: pruebas automatizadas en esES, esMX, enUS y enGB. Contador propio y restablecimiento de posiciones comprobados fuera de combate en el cliente español. Pendientes: contador en combate, aliado real y cliente inglés real.

## 0.5.0-beta.2

- Replace the rectangular bars with segmented curves: mirrored on the left for YOU and on the right for ALLY. Both use bright yellow with the existing red bottom quarter.
- Lighten both colors: a more luminous lemon yellow and a lighter coral red for the warning segment.
- Bundle the two neutral curve textures from Shield Aura Forever 1.2.0 under MIT, with full attribution and license. No runtime dependency on that addon.
- Use compact 34 x 132 defaults near the character. Migrate the old default size/positions once while retaining customized dimensions, positions, saved references and lock state.
- Preserve native absorption rendering, rank references, combat handling, group visibility and Spanish/English support.

Sustituye las barras rectas por curvas segmentadas en espejo, ambas amarillo brillante y con el cuarto inferior rojo. Conserva los ajustes personalizados y el seguimiento de absorción. Incluye créditos y licencia MIT de las dos texturas de Shield Aura Forever.

## 0.5.0-beta.1

Author: @ZanoX

- Restrict tracking to priests. Other classes receive an inactive notice and settings information, without shield bars, combat event tracking or periodic updates.
- Keep tracking inactive when required client APIs are unavailable.
- Add the @ZanoX signature to the settings panel.
- Reject protected amounts during manual calibration: a positive value cannot be verified safely. Use a fresh normal spell cast for automatic capture or enter a numeric fallback.
- Fix shared-unit reference restoration: when player and target refer to the same GUID, both bars use the captured cache amount even if they observed the record before capture. Preserve manual overrides.
- Prepare English-first distribution documentation and an All Rights Reserved license permitting free download and personal use.

Beta status: the ally timing correction below still awaits live confirmation; an actual English-language client has not been tested. Prior own-cast tracking was verified in combat on the Spanish client. Simulated checks are documented separately in the project's validation record.

## 0.4.3

- Match selected-ally casts with absorption updates instead of assuming the new amount is available at spell success.
- Retain the latest matching update received before success, or wait up to one second for an update after success. Apply the reference once.
- Prevent aura fallback from capturing the ally reference while that cast is pending; cancel pending captures on identity, target or manual-reference changes, failure, interruption or reset.
- Preserve synchronous self-cast capture and identical tracking logic across Spanish and English clients.

This change addresses the reproduced case where the ally showed positive remaining absorption with an empty bar after an early zero reference.
