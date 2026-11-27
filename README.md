# VecinGo

Gestión de gastos de tu comunidad. Web app para que los vecinos de C/ Joan Plans, 5 (Sabadell) controlen las cuentas que presenta la administradora: gastos por partida, cuotas y morosos, honorarios, revisión de cuotas y cartas para pedir explicaciones.

## Cómo funciona

- `index.html` es toda la aplicación (un solo archivo, sin compilación).
- Los datos viven en **Supabase** (proyecto `nuuhktssbnilbiwdmybw`). La página solo lleva la clave pública; la seguridad la ponen las reglas de la base de datos.
- Para entrar hay que estar dado de alta: cada persona pone su email y recibe un enlace de acceso, sin contraseña.
  - **Vecino**: consulta todo.
  - **Junta**: además sube documentos, cambia datos y da acceso a otros vecinos (Vecinos → Acceso de vecinos).
- Cada cambio queda registrado en la tabla `docs_historial`: qué cambió, quién y cuándo.

## Puesta en marcha

La base de datos ya está creada y cargada en el proyecto `nuuhktssbnilbiwdmybw`. `supabase/schema.sql` sirve para reconstruirla en otro proyecto (después habría que ejecutar `datos.sql`, que se guarda fuera del repositorio porque contiene importes y deudas por piso).

1. En Supabase → Authentication → URL Configuration, pon como *Site URL* la dirección donde publiques la web (por ejemplo, `https://TU_USUARIO.github.io/vecingo/`) y añádela también en *Redirect URLs*. Sin esto, el enlace del email no lleva de vuelta a la app.
2. Publica la carpeta, por ejemplo con GitHub Pages: Settings → Pages → Deploy from a branch → `main` / raíz.

Para probar en local: `python3 -m http.server 8000` y abre http://localhost:8000 (añade también esa URL en *Redirect URLs*).

## Limitaciones de esta versión

La lectura automática de facturas y extractos con IA solo funciona en la versión de VecinGo publicada dentro de Claude. Aquí los documentos se guardan en Supabase Storage y sus datos se introducen a mano.

## Origen de los datos

Liquidaciones de la administradora presentadas en las juntas de 2024, 2025 y 2026, transcritas y comprobadas contra sus propios totales. No están verificadas todavía con facturas ni extractos bancarios.
