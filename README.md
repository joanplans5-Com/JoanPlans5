# VecinGo

Gestión de gastos de tu comunidad. Web app para que los vecinos de C/ Joan Plans, 5 (Sabadell) controlen las cuentas que presenta la administradora: gastos por partida, cuotas y morosos, honorarios, revisión de cuotas y cartas para pedir explicaciones.

## Archivos

| Archivo | Qué contiene |
|---|---|
| `index.html` | La aplicación completa (HTML, CSS y JavaScript en un solo archivo). |
| `administradora.json` | Transcripción de las liquidaciones 2023-24, 2024-25 y 2025-26, cobros por piso y puntos a revisar. |
| `vecinos.json` | Pisos, cuotas trimestrales y pagos declarados. Se usa cuando la app se abre fuera de Claude. |

## Dos formas de usarla

**Dentro de Claude (versión completa).** La app publicada en Claude guarda los datos de forma compartida, permite subir facturas y extractos y lee los documentos con Claude.

**Fuera de Claude, por ejemplo en GitHub Pages (versión de consulta).** Se ven todas las secciones con los datos de `administradora.json` y `vecinos.json`, pero no se pueden subir documentos ni guardar cambios.

Para verla en local, sirve la carpeta con cualquier servidor estático (abrir el archivo con doble clic no carga los JSON):

```
python3 -m http.server 8000
```

y abre http://localhost:8000.

Para publicarla en GitHub Pages: Settings → Pages → Deploy from a branch → `main` / raíz.

## Privacidad

Los JSON incluyen importes por piso y qué pisos tienen deuda. Mantén el repositorio **privado**. Si activas GitHub Pages en un repositorio público, cualquiera con el enlace podrá ver esos datos.

## Origen de los datos

Las cifras salen de los PDF de convocatoria de junta de 2024, 2025 y 2026. Lo que declara la administradora no está verificado todavía con facturas ni extractos bancarios.
