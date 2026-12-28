# Priest Shield Forever — 1.0.0

By @ZanoX · WoW: Forever 1.60.1 · Interface 16001 · Priest only

## OctoWoW edition (1.0.0-octowow.3)

OctoWoW is a 1.12 server played with the Forever client. The remaining absorb amount does not reach the client, so by default (`source octo`):

- the curve disappears with the buff. Each absorbed hit lowers it by an **estimate**: the size of a recent hit taken without shield (`/efshield estimate off` keeps it full);
- the number is the **capacity of the shield's rank** (`max 942`), read from the spell tooltip, or vanilla values if there is none. It is **not** what is left. Healing power is not added;
- the pale line is the client's own shield duration;
- another priest's shield is drawn the same way.

`/efshield max N` corrects the capacity, `/efshield max auto` reads the tooltip again. `/efshield source native` restores the original behaviour, for a client that does provide absorb amounts. `/efshield diag` prints what the client answers.

In game, the full curve, the number and its removal when the shield breaks were checked on yourself with 1.0.0-octowow.2, and the ally bar works on a grouped player. With 1.0.0-octowow.3, the estimated drain was confirmed in game. The sections below describe the original addon and apply to `source native`.

## English

**Version 1.0.0 for WoW: Forever 1.60.1.** Previously named Shield Forever. Keep the `EscudoForever` folder when updating; your character settings and existing commands are preserved. The in-game title is Priest Shield Forever.

Two mirrored curves made of rounded rectangles show **total absorption**: YOU on the left, ALLY on the right. Both are bright yellow with a red bottom quarter. The ally requires a party or raid and a selected friendly target. Absorption and its number disappear at zero.

The **pale outer line** shows the remaining Power Word: Shield duration. The client identifies the shield by spell ID and manages its duration directly, including in combat. This replaces the numeric countdown. It is independent of the absorption reference and does not estimate shield duration from a cast. It disappears when the shield buff ends, even if other absorption remains.

The optional **purple inner line** is a **15-second estimate of Weakened Soul**, started by your successful shield casts with an identified recipient. Enable **Weakened Soul (estimated)** in settings. It is off by default and may remain after the shield is consumed. The client restricts identifying this specific friendly debuff in combat; this line is not a reading of its actual duration. It does not detect other priests' casts, unknown recipients, early removal or duration modifiers. Enabling the option does not reconstruct earlier casts; reloading or changing world clears estimates. Turning it off clears its estimates too. Absence of this line does not guarantee that you can apply another shield.

The rectangles now have fully rounded ends, softer edges, a more pronounced curve and thicker side lines. The default canvas is 48 × 180; only the previous default pair (34 × 132) upgrades automatically once. Custom dimensions and positions are preserved.

Duration lines allow subpixel movement. The preview and optional estimate update every rendered frame; real shield timing remains client-managed, including in combat. The absorption number and YOU/ALLY label align with the bottom segment of each curve, also when resizing. There is no numeric seconds countdown.

Absorption numbers use the same bright yellow as the shield, with a stronger dark outline and a subtle downward shadow. The saved text size is preserved.

Open settings with `/efshield`, `/escudo`, or the minimap icon. Width, height, opacity and text size are saved per character. Distance from center and Vertical position align both bars symmetrically. Opening settings preserves their current positions; separate dragging remains available. **Reset bars** restores width 48, height 180, opacity 100%, text size 14, distance 95 and vertical position 12, preserving lock state, references and the optional Weakened Soul setting.

**Preview both bars · 15 s** works while solo, including both duration lines and the purple estimate if enabled. Press again to stop. Preview stops when combat begins and never changes real timer data. Visual editing is locked in combat.

Use your normal shield button. Confirmed self-casts capture an initial absorption reference; selected-ally casts also correlate their absorption update, allowing up to one second after success. Later damage does not repeatedly recalibrate it. Unknown casts retain the previous reference or saved numeric fallback. The reference is a snapshot, not a guaranteed theoretical maximum; other shields and damage before capture can affect it. Automatic references last only for the session.

Other classes are inactive: no bars, combat tracking or periodic updates. Forever is the only supported WoW edition. The interface uses Spanish for esES/esMX and English otherwise; both command languages work in either client.

**Install:** put `EscudoForever` directly in `_forever_/Interface/AddOns`, then reload or restart. No addon dependencies.

| Action | English | Español |
| --- | --- | --- |
| Settings | `/efshield` | `/escudo` |
| Move | `/efshield move` | `/escudo mover` |
| Lock | `/efshield lock` | `/escudo bloquear` |
| Preview | `/efshield test` | `/escudo prueba` |
| Saved fallback | `/efshield max 500 self` | `/escudo max 500 yo` |
| Ally fallback | `/efshield max 500 ally` | `/escudo max 500 aliado` |
| Manual capture | `/efshield calibrate self` | `/escudo calibrar yo` |
| Width | `/efshield width 48` | `/escudo ancho 48` |
| Height | `/efshield height 180` | `/escudo alto 180` |
| Reset all settings | `/efshield reset` | `/escudo reset` |

Move, preview, resize and manually calibrate out of combat. Manual calibration rejects protected amounts; cast a new shield normally for automatic capture or enter a numeric fallback.

## Español

**Versión 1.0.0 para WoW: Forever 1.60.1.** Antes llamado Shield Forever. Conserva la carpeta `EscudoForever` al actualizar; se mantienen los ajustes de cada personaje y los comandos existentes. Dentro del juego aparece como Priest Shield Forever.

Dos curvas en espejo de rectángulos redondeados muestran la **absorción total**: TÚ a la izquierda, ALIADO a la derecha, ambas amarillo brillante con el cuarto inferior rojo. El aliado requiere grupo o banda y un objetivo amistoso seleccionado. La absorción y su cifra se ocultan al llegar a cero.

La **línea exterior clara** muestra la duración restante real de Palabra de poder: escudo y sustituye los segundos numéricos. El cliente identifica el escudo por su ID y gestiona directamente el tiempo, también en combate. No depende de la referencia de absorción ni estima la duración desde el lanzamiento. Desaparece al terminar el bufo aunque quede absorción de otro origen.

La **línea interior violeta** es una **estimación de 15 segundos de Alma debilitada**, desde tus lanzamientos correctos de escudo con destinatario identificado. Se activa en **Alma debilitada (estimada)** y está desactivada por defecto. Puede continuar al consumirse el escudo. El cliente restringe identificar este perjuicio amistoso concreto en combate: esta barra no lee su duración real. No detecta lanzamientos de otros sacerdotes, destinatarios desconocidos, eliminaciones anticipadas ni modificadores de duración. Activarla no reconstruye lanzamientos anteriores; recargar, cambiar de mundo o desactivar la opción borra las estimaciones. Que no aparezca no garantiza que puedas volver a poner escudo.

Los rectángulos tienen ahora extremos completamente redondeados, bordes suavizados, mayor curvatura y líneas laterales más gruesas. El tamaño por defecto es 48 × 180; solo el par anterior por defecto (34 × 132) se actualiza automáticamente una vez. Se conservan tamaños personalizados y posiciones.

Las líneas de tiempo permiten movimiento entre píxeles. La vista previa y la estimación opcional se actualizan en cada fotograma; la duración real del escudo sigue gestionada por el cliente, también en combate. La cifra de absorción y TÚ/ALIADO se alinean con el segmento inferior de cada curva, también al cambiar el ancho. No hay cuenta atrás numérica de segundos.

Las cifras de absorción usan el mismo amarillo brillante del escudo, con contorno oscuro más definido y una sombra inferior discreta. Se conserva el tamaño de texto guardado.

Abre `/escudo` o el icono del minimapa. El menú permite cambiar ancho, alto, opacidad, texto y colocación simétrica, guardados por personaje. **Restablecer barras** recupera ancho 48, alto 180, opacidad 100 %, texto 14, distancia al centro 95 y posición vertical 12. Conserva bloqueo, referencias y la opción de Alma debilitada. `/escudo reset` restablece todos los ajustes.

La **vista previa de ambas · 15 s** muestra ambas barras estando solo, con sus líneas de duración y la violeta si está activada. Se detiene al pulsar de nuevo o entrar en combate, sin alterar los temporizadores reales. Los ajustes visuales se bloquean durante el combate.

Usa tu botón habitual de escudo. La referencia se captura una vez por lanzamiento identificado; para el aliado se relaciona también su actualización de absorción, esperando como máximo un segundo. Los golpes posteriores no recalibran repetidamente el máximo. Otros escudos o daño anterior a la lectura pueden afectar esa referencia inicial; no es una capacidad teórica garantizada. Las capturas automáticas duran durante la sesión, mientras las reservas numéricas y los ajustes se guardan por personaje.

Solo funciona en WoW Forever y con sacerdotes; otras clases quedan inactivas. Textos en español e inglés, con ambos idiomas de comandos disponibles. Instala `EscudoForever` dentro de `_forever_/Interface/AddOns` y recarga. Mueve, prueba, redimensiona y calibra fuera de combate. La calibración manual rechaza cantidades protegidas; usa un escudo nuevo o una reserva numérica.

## Credits and license / Créditos y licencia

The current rectangles and side-line textures are original Priest Shield Forever assets, procedurally generated without copying Priest Shield Visualizer code or images. Its Rectangles appearance inspired the layout. Legacy Shield Aura Forever textures remain bundled with their MIT notice, but are not used by the current style.

Los rectángulos y líneas actuales son recursos originales de Priest Shield Forever, generados sin copiar código ni imágenes de Priest Shield Visualizer. Su aspecto Rectangles inspiró la disposición. Las antiguas texturas de Shield Aura Forever siguen incluidas con su licencia MIT, aunque el estilo actual no las utiliza.

Free download and use; original material has all rights reserved. Descarga y uso gratuitos; material original con todos los derechos reservados. See / consulta `LICENSE.txt`, `THIRD_PARTY_NOTICES.txt` and `CHANGELOG.md`.
