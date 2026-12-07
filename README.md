# Despensa & Cocina

App familiar para planear la comida de la semana: recetas con ingredientes medidos, porciones escaladas al número de comensales (adultos + factor por niño), calorías y macros por porción, menú semanal y lista del súper generada automáticamente.

## Estructura

| Ruta | Qué es |
|---|---|
| `public/index.html` | La app completa (HTML + CSS + JS, sin build). |
| `public/config.js` | URL y anon key de Supabase (públicas; la seguridad está en RLS). Vacío = modo local. |
| `supabase/migrations/0001_hogares.sql` | Tablas `hogares`, `miembros`, `invitaciones`, políticas RLS, función `unirse_hogar` y tiempo real. |
| `wrangler.jsonc` | Deploy como sitio estático en Cloudflare Workers. |

## Modelo de datos

Cada **hogar** guarda todo el estado de la app en `hogares.estado` (jsonb) y `hogares.ts` (ms de la última edición). Las cuentas del mismo hogar comparten esa fila; gana la edición más reciente. Cambios en un dispositivo llegan a los demás por Supabase Realtime. La app también guarda una copia en `localStorage` para funcionar sin conexión.

Inicio de sesión: código o enlace por correo (Supabase Auth, OTP). Para que el correo traiga el código de 6 dígitos, la plantilla *Magic Link* de Supabase debe incluir `{{ .Token }}`.

## Puesta en marcha

1. **Supabase:** crear proyecto, ejecutar `supabase/migrations/0001_hogares.sql`, copiar URL y anon key a `public/config.js`. En *Authentication → URL Configuration* poner la URL del sitio como *Site URL* y en *Redirect URLs*.
2. **Cloudflare:** *Workers & Pages → Create → Import a repository* con este repo. Comando de deploy: `npx wrangler deploy`. Cada push a `main` publica.
3. Local: `npx wrangler dev` y abrir http://localhost:8787.
