# Carpeta de modelos 3D (.glb)

Coloca aquí los modelos en formato **.glb** (glTF 2.0 binario) de los cuerpos
celestes. Los nombres de archivo deben coincidir **exactamente** con esta lista
(todo en minúsculas):

| Archivo        | Cuerpo celeste |
| -------------- | -------------- |
| `sol.glb`      | Sol            |
| `mercurio.glb` | Mercurio       |
| `venus.glb`    | Venus          |
| `tierra.glb`   | Tierra         |
| `luna.glb`     | Luna (Tierra)  |
| `marte.glb`    | Marte          |
| `fobos.glb`    | Fobos (Marte)  |
| `deimos.glb`   | Deimos (Marte) |
| `jupiter.glb`  | Júpiter         |
| `io.glb`       | Ío (Júpiter)    |
| `europa.glb`   | Europa (Júpiter)|
| `ganimedes.glb`| Ganímedes (Júpiter) |
| `calisto.glb`  | Calisto (Júpiter) |
| `saturno.glb`  | Saturno        |
| `urano.glb`    | Urano          |
| `neptuno.glb`  | Neptuno        |

> Si un archivo **no existe**, la aplicación genera automáticamente una esfera
> de reemplazo con un color representativo, así que la experiencia funciona
> igual desde el primer arranque.

## Dónde descargar los modelos

Sitios con modelos gratuitos en formato `.glb` (elige la opción "Download GLB"
o "Download glTF → .glb"):

- **Poly Pizza** — https://poly.pizza (busca "sun", "earth", "jupiter"...)
- **Sketchfab** — https://sketchfab.com (filtra por *Downloadable*; los modelos
  CC requieren atribución)
- **Kenney** — https://kenney.nl (packs con licencia CC0)

## Consejos

- Archivos pequeños (< 5–10 MB) cargan mucho más rápido en el móvil.
- Si un modelo aparece enorme o diminuto, ajusta `factorEscalaModelo` en
  `lib/data/cuerpos_celestes.dart` para ese cuerpo.
- Los modelos con animaciones internas no se reproducen (Sceneform); la
  rotación la anima la propia app.
- El anillo de Saturno se genera siempre por código: no busques un
  `anillo_saturno.glb`.
