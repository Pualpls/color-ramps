# Color Ramps (para Aseprite 1.3+)

[Español](#español) | [English](#english)

---

## Español

Generador unificado de **rampas de color para Pixel Art** (`Shade`, `Light`, `Hue` y `Puente Suave/RGB/HSL`) + **Mapa de Paleta conectado e interactivo** en cuadrícula de `16×16 px` para **Aseprite 1.3+**.

### ¿Qué hace?
- **Ventana principal compacta y autoajustada (`Rampas de Color`):**
  - Cuadros fijos de `16×16 px` continuos (sin deformarse) con ancho y alto bloqueados automáticamente al número de tonos.
  - **Fila protagonista dedicada para `Principal` y `Secundario`**, con intercambio rápido (`<>`), captura (`Get`), sincronización inteligente (`Auto`) y vista de valores en escala de grises (`Gris`).
  - **4 rampas simultáneas en vivo:**
    - `Shade` (`Sol` cálido/frío o `Arco` cromático).
    - `Light` (luminosidad pura).
    - `Hue` (`Paso` continuo o `Armon` armónico).
    - `Puente` entre el color `Principal` y `Secundario` (`Suave` perceptual, `RGB` o `HSL`).
  - **Historial + Pines dorados:** fija hasta 8 colores favoritos para tenerlos siempre a mano.
  - **Integración directa con la paleta del sprite:** marca los colores que ya existen en tu paleta y permite agregar cualquier rampa con `+` (compatible con `Ctrl+Z`).
  - **Barras con aplicación instantánea:** ajusta `Tonos (3–15)`, `Puente (1–14)` y `Ajustes` plegables (`Matiz`, `Satur.`, `Luz`, `Reset`) arrastrando, con rueda del ratón o escribiendo el número directamente sin necesidad de presionar `Enter`.

- **Módulo integrado `Paleta` (`Mapa de Paleta` conectado):**
  - Genera redes reales de paletas conectadas para pixel art con **progresión estricta de valor en escala de grises** (cálidos ligeramente más luminosos que fríos, grises balanceados con temperatura sutil y polos oscuro/claro estilizados sin negro ni blanco puros).
  - **Familias hermanas unificadas e influencia armónica:** `Tierra + Arena + Piel` se unen en una sola rampa continua (`café → piel → arena`), `Viol. + Rosa + Lila` forman una sola rampa continua (`violeta → rosa → lila`), `Verde + Oliva` se integran en bosque/musgo y `Acero` tiñe los neutros a pizarra metálica — evitando ramas redundantes y ajustando su cohesión según `Conexion %`.
  - **Cantidad exacta de colores (`Colores: 3–64`)**, con ajuste fino de 1 en 1 con la rueda del ratón, y **20 familias en cuadrícula `4×5`** (`Gris`, `Acero`, `Tierra`, `Arena`, `Piel`, `Ocre`, `Oro`, `Naranj.`, `Coral`, `Rojo`, `Vino`, `Rosa`, `Lila`, `Viol.`, `Indigo`, `Azul`, `Agua`, `Menta`, `Verde`, `Oliva`) con muestra de color en vivo (`clic derecho` sobre una familia la aísla en 1 clic).
  - **Dos modos de azar:** **`Azar`** genera otra variación armónica manteniendo tus familias y total actual; **`Mix`** propone paletas realmente distintas cada vez (cambiando cantidad entre `6–34` colores, familias, saturación, contraste, conexión y matiz).
  - **4 órdenes sobre el mismo conjunto exacto de colores (`Red`, `Arbol`, `Sueltas`, `Vacio`):** alterna entre anillo horizontal (`Red`), tronco vertical con ramas abiertas a izquierda y derecha (`Arbol`), filas separadas (`Sueltas`) o lienzo vacío (`Vacio`). También permite importar la paleta actual del sprite con **`<- Importar`** (clic derecho la ordena por familia de oscuro a claro) y reorganizarla entre `Red`, `Arbol` y `Sueltas`.
  - **4 herramientas interactivas sobre la cuadrícula `18×11`:**
    - `Elegir`: toma colores hacia `Principal` (clic izq) o `Secundario` (clic der), planta `Principal` en celdas vacías o **arrastra cualquier cuadro** para moverlo o intercambiarlo de lugar (compatible con `Ctrl+Z`).
    - `Puente`: une 2 colores rodeando obstáculos; si están lejos, crea **`Largo puente` (`1–8`, visible solo en modo `Puente`)** tonos intermedios + **1 falso duplicado** del destino (enlazado en dorado al pasar el cursor y sin inflar el conteo de colores únicos). Cambiar `Largo puente` redimensiona en vivo el último puente trazado.
    - `Rama`: saca una rampa nueva hacia luz (derecha/arriba) o sombra (izquierda/abajo; clic derecho invierte).
    - `Borrar`: limpia celdas con clic, botón medio o arrastre (`Ctrl+Z` deshace y `Ctrl+Shift+Z` / `Ctrl+Y` rehace hasta 20 pasos).
  - **Favoritas con respaldo seguro (hasta 12 paletas):** barra lateral derecha (`+` y estrella dorada) con vista previa completa de toda la gama, guardado dedicado en `goblind_palettes.json` + copia automática `.bak`, exportación/importación de respaldo `.json` y exportación individual a `.gpl` (GIMP/Aseprite).
  - **Bilingüe Español / English + cuadros flotantes explicativos con retardo suave** en todos los botones, modos y barras de ambas ventanas, más controles en vivo de `Conexion %`, `Matiz`, `Satur. %`, `Contraste`, `Reset` y exportación ordenada por rampas conectadas con **`Reemplazar (N)`** o **`+ Agregar (N)`**.

### Tutorial paso a paso (Cómo usarlo)
1. **Instalación:**
   - Descarga `ColorRamps.lua`.
   - En Aseprite ve a `File > Scripts > Open Scripts Folder` y guarda el archivo ahí.
   - Ejecuta `File > Scripts > Rescan Scripts Folder`.
2. **Asigna un atajo (recomendado):**
   - Ve a `Edit > Keyboard Shortcuts`, busca `ColorRamps` y asígnale una tecla rápida. Al volver a pulsarla, la ventana se cierra guardando tu configuración y posición.
3. **Genera rampas desde tus colores:**
   - Con `Auto` activado, elige cualquier color en Aseprite y las 4 rampas se actualizarán al instante.
   - Haz clic izquierdo en cualquier cuadro de las rampas para enviarlo a `Principal` (o clic derecho para `Secundario`) y clic derecho en `Hist` para fijar Pines dorados.
   - Pulsa `+` al final de una fila para añadir esa rampa a la paleta de tu sprite.
4. **Crea o edita una paleta completa conectada:**
   - Pulsa **`Paleta`** arriba a la derecha para abrir el **Mapa de Paleta**.
   - Activa las familias que quieras incluir (clic derecho en una familia para dejarla sola), elige cuántos **`Colores`** totales quieres (`3–64`), prueba **`Azar`** o **`Mix`**, o trae tu paleta actual con **`<-Sprite`**.
   - Cambia entre **`Red`**, **`Arbol`** y **`Sueltas`**, usa **`Puente`** o **`Rama`** para expandir conexiones a medida, revisa valores con **`Gris`** y aplícala a tu sprite con **`Reemplazar (N)`** o **`+ Agregar (N)`**.

## Otros scripts de esta colección (Aseprite 1.3+)

- **[paperdoll-browser](https://github.com/Pualpls/paperdoll-browser)** — Navegador jerárquico de prendas, cabello y capas con miniaturas en vivo para Aseprite 1.3+.
- **[tag-navigator](https://github.com/Pualpls/tag-navigator)** — Navegador en árbol de Tags anidados con despliegue inline y salto rápido de frames para Aseprite 1.3+.
- **[sheet-grid-editor](https://github.com/Pualpls/sheet-grid-editor)** — Editor en cuadrícula por Tags estilo Pyxel Edit, recorte visual X/Y con zoom, herramientas de dibujo/selección y playback en vivo para Aseprite 1.3+.
- **[8dir-turntable](https://github.com/Pualpls/8dir-turntable)** — Comparador de perspectivas en 8 direcciones, giro de pose (turntable) y exportación GIF/PNG con espejo automático para Aseprite 1.3+.

## Comunidad Latina de Pixel Art (Discord)

¿Haces pixel art, animaciones o videojuegos 2D? Únete a la **Comunidad Latina de Pixel Art** en Discord para compartir avances, pedir feedback, resolver dudas de Aseprite y conectar con otros artistas:

👉 **Únete aquí:** https://discord.gg/8zXN2X75T


## Actualizaciones (`v1.0.0`)

Para enterarte automáticamente cuando salga una nueva versión sin que el script ejecute comandos externos, haz clic en **`Watch` → `Custom` → marca `Releases`** en la parte superior de este repositorio.

## Autor y contacto

- **Portafolio:** [GoblinDl Portfolio](https://pualpls.github.io/goblind/)
- **X (Twitter):** [@GoblinDl](https://x.com/GoblinDl)
- **Reportar errores o sugerencias:** Abre un Issue en este repositorio.


---

## English

Unified **pixel-art color ramp generator** (`Shade`, `Light`, `Hue`, and `Suave/RGB/HSL Bridge`) + **interactive connected Palette Map** built on fixed `16×16 px` swatches for **Aseprite 1.3+**.

### Features
- **Compact auto-fitted main window (`Rampas de Color`):**
  - Seamless fixed `16×16 px` swatches (never stretched) inside a locked window that automatically grows and shrinks with your tone count.
  - **Dedicated hero row for `Principal` (Primary) & `Secundario` (Secondary)** colors, with 1-click swap (`<>`), manual `Get`, smart `Auto` sync, and grayscale value preview (`Gris`).
  - **4 live simultaneous ramps:**
    - `Shade` (`Sol` warm-light/cool-shadow or `Arco` hue-arc shading).
    - `Light` (pure lightness).
    - `Hue` (`Paso` continuous step or `Armon` harmonic angles).
    - `Puente` (Bridge) between `Principal` and `Secundario` (`Suave` perceptual blend, `RGB`, or `HSL`).
  - **History + Golden Pins:** right-click history chips to pin up to 8 favorite colors across sessions.
  - **Direct sprite palette integration:** marks colors already present in your active palette and appends any ramp via `+` with native `Ctrl+Z` undo support.
  - **Instant Enter-free sliders & numeric boxes:** adjust `Tonos (3–15)`, `Puente (1–14)`, and collapsible `Ajustes` (`Matiz`, `Satur.`, `Luz`, `Reset`) by dragging, mouse wheel, or typing numbers with immediate live updates.

- **Built-in `Paleta` module (`Mapa de Paleta` connected web):**
  - Procedural hue-wheel palette engine with **strict grayscale value hierarchy** (warms slightly brighter than cools, subtly tinted harmonious grays, and styled dark/light poles without pure black or pure white).
  - **Unified sister families & harmonic cross-influence:** `Earth + Sand + Skin` merge into a single continuous ramp (`brown → skin → sand`), `Viol. + Pink + Lilac` merge into one continuous ramp (`violet → rose → lilac`), `Green + Moss` integrate into deep forest/moss, and `Steel` tints neutrals into cool metallic slate — preventing redundant offshoots while scaling cohesion with `Connect %`.
  - **Exact color count (`Colors: 3–64`)**, 1-by-1 mouse-wheel stepping, and **20 family chips in a `4×5` grid** (`Gray`, `Steel`, `Earth`, `Sand`, `Skin`, `Ochre`, `Gold`, `Orange`, `Coral`, `Red`, `Wine`, `Pink`, `Lilac`, `Viol.`, `Indigo`, `Blue`, `Cyan`, `Mint`, `Green`, `Moss`) with live color previews (`right-click` any family chip to solo it in 1 click).
  - **Two randomize buttons:** **`Rand`** (`Azar`) generates another harmonic variation keeping your current families and color count; **`Mix`** proposes genuinely diverse palettes each click (varying color count `6–34`, families, saturation, contrast, connection, and hue).
  - **4 spatial layouts sharing the exact same RGB color set (`Web`, `Tree`, `Loose`, `Empty`):** switch between closed horizontal ring (`Web`), vertical central trunk with open left/right branches (`Tree`), separated rows (`Loose`), or an empty canvas (`Empty`). Import your active sprite palette anytime with **`<- Import`** (right-click sorts dark→light by family) and relayout it across `Web`, `Tree`, and `Loose`.
  - **4 direct interactive grid tools (`18×11` canvas):**
    - `Pick`: left-click sends to `Primary`, right-click sends to `Secondary`, left-click on an empty cell plants `Primary`, or **drag any swatch** to move or swap cells (with `Ctrl+Z` undo).
    - `Bridge`: pathfinds around existing colors; for distant targets, creates **`Bridge len` (`1–8`, shown contextually in `Bridge` mode)** intermediate tones + **1 portal duplicate** of the target color (linked with golden hover highlight without inflating unique color counts). Changing `Bridge len` resizes the last placed bridge live.
    - `Branch`: sprouts a new shaded ramp toward light (right/up) or shadow (left/down; right-click inverts direction).
    - `Erase`: click, middle-click, or drag to clear cells (`Ctrl+Z` undo and `Ctrl+Shift+Z` / `Ctrl+Y` redo up to 20 steps).
  - **Safe Favorites drawer (up to 12 palettes):** right-side rail (`+` and golden star) showing the full gamut strip of each saved palette, stored in a dedicated `goblind_palettes.json` + automatic `.bak` backup, with `.json` backup export/import and per-slot `.gpl` palette export.
  - **Bilingual English / Español UI + delayed floating tooltips** across all buttons, modes, and sliders in both windows, plus live `Connect %`, `Hue`, `Satur. %`, `Contrast`, `Reset`, and connected-ramp **`Replace (N)`** / **`+ Append (N)`** palette export.

### Quick Tutorial
1. **Install:**
   - Download `ColorRamps.lua`.
   - In Aseprite, open `File > Scripts > Open Scripts Folder` and drop the `.lua` file inside.
   - Run `File > Scripts > Rescan Scripts Folder`.
2. **Assign a shortcut (recommended):**
   - Open `Edit > Keyboard Shortcuts`, search for `ColorRamps`, and bind a hotkey. Pressing it again closes the window and saves your state.
3. **Build ramps from single colors:**
   - Keep `Auto` enabled to watch all 4 ramps react live as you pick colors in Aseprite.
   - Left-click any swatch to set `Principal` (or right-click for `Secundario`), right-click `Hist` chips to pin golden favorites, and click `+` to add a ramp to your sprite's palette.
4. **Generate & sculpt full connected palettes:**
   - Click **`Paleta`** in the top-right corner to open **Mapa de Paleta**.
   - Toggle the color families you want (right-click a chip to solo it), set your exact **`Colores`** budget (`3–64`), try **`Azar`** or **`Mix`**, or pull your active sprite palette with **`<-Sprite`**.
   - Switch freely between **`Red`**, **`Arbol`**, and **`Sueltas`**, add custom bridges or branches with **`Puente`** and **`Rama`**, check value contrast with **`Gris`**, and send the palette to your sprite with **`Reemplazar (N)`** or **`+ Agregar (N)`**.

## Related Aseprite Scripts

- **[paperdoll-browser](https://github.com/Pualpls/paperdoll-browser)** — Hierarchical outfit, hair & layer browser with live thumbnails and slot exclusivity for Aseprite 1.3+.
- **[tag-navigator](https://github.com/Pualpls/tag-navigator)** — Hierarchical tag tree navigator with inline expand, drill-down and quick frame jump for Aseprite 1.3+.
- **[sheet-grid-editor](https://github.com/Pualpls/sheet-grid-editor)** — Pyxel Edit-style cropped tag-grid editor, interactive visual X/Y cropper with zoom, drawing/selection tools & real-time playback for Aseprite 1.3+.
- **[8dir-turntable](https://github.com/Pualpls/8dir-turntable)** — 8-direction perspective comparator, pose turntable by frame index & auto-mirrored GIF/PNG export for Aseprite 1.3+.

## Updates (`v1.0.0`)

To get notified automatically when a new version is released without the script running external commands, click **`Watch` → `Custom` → check `Releases`** at the top of this repository.

## Author & Contact

- **Portfolio:** [GoblinDl Portfolio](https://pualpls.github.io/goblind/)
- **X (Twitter):** [@GoblinDl](https://x.com/GoblinDl)
- **Bug reports & feature requests:** Please open an Issue in this repository.
