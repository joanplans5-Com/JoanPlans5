# VecinGo

Gestión de gastos de tu comunidad. Web app para que los vecinos de C/ Joan Plans, 5 (Sabadell) controlen las cuentas que presenta la administradora: gastos por partida, cuotas y morosos, honorarios, revisión de cuotas y cartas para pedir explicaciones.

## Cómo funciona

- `index.html` es toda la aplicación (un solo archivo, sin compilación).
- Los datos viven en **Supabase** (proyecto `nuuhktssbnilbiwdmybw`). La página solo lleva la clave pública; la seguridad la ponen las reglas de la base de datos.
- Se entra con usuario (email) y contraseña. No hay registro libre: los usuarios los crea el administrador.
  - **Administrador** (Joan Plans, joanplans5@googlemail.com): ve y cambia todo, sube documentos y gestiona los usuarios en la sección «Usuarios» del menú, con su fecha de alta y su último acceso.
  - **Consulta**: el resto de vecinos; solo pueden ver.
  - Cada usuario puede cambiar su contraseña desde «Cambiar mi contraseña».
- Cada cambio queda registrado en la tabla `docs_historial`: qué cambió, quién y cuándo.

## Puesta en marcha

La base de datos ya está creada y cargada en el proyecto `nuuhktssbnilbiwdmybw`. `supabase/schema.sql` sirve para reconstruirla en otro proyecto (después habría que ejecutar `datos.sql`, que se guarda fuera del repositorio porque contiene importes y deudas por piso).

1. Recomendado: en Supabase → Authentication → Sign In / Providers, desactiva «Allow new users to sign up», para que nadie pueda crearse una cuenta por su cuenta.
2. Publica la carpeta, por ejemplo con GitHub Pages: Settings → Pages → Deploy from a branch → `main` / raíz.

Para probar en local: `python3 -m http.server 8000` y abre http://localhost:8000.

## Limitaciones de esta versión

La lectura automática de facturas y extractos con IA solo funciona en la versión de VecinGo publicada dentro de Claude. Aquí los documentos se guardan en Supabase Storage y sus datos se introducen a mano.

## Origen de los datos

Liquidaciones de la administradora presentadas en las juntas de 2024, 2025 y 2026, transcritas y comprobadas contra sus propios totales. No están verificadas todavía con facturas ni extractos bancarios.
