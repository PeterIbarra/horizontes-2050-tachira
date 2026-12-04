# Horizontes Venezuela 2050 · Táchira — Tablero de futuros

*Anticipando futuros desde las juventudes.* Página estática (un solo `index.html`) para el taller participativo de prospectiva con juventudes del Táchira. Sigue la arquitectura del tablero de Mérida: GitHub + Vercel + Supabase. Esta edición usa **un proyecto de Supabase propio**, con datos independientes de los de Mérida.

## Sesiones

El tablero funciona por sesiones: Sesión 1 · Táchira, Sesión 2 · Universidad Metropolitana y Sesión 3 · Universidad Monteávila. Cada sesión tiene sus propios grupos, votos, ruedas, notas y señales nuevas, y también su propio título, preguntas y **banco de señales** (`sesiones.banco`). La Sesión 1 usa el banco del Táchira incluido en la página.

- Los participantes solo ven la sesión de su enlace (`?s=s2`, por ejemplo). Sin `?s=`, la página abre la sesión abierta más reciente.
- Una sesión **cerrada** se puede consultar, pero solo los relatores pueden escribir en ella; la base de datos lo impone.
- Los relatores ven el selector y pueden cambiar de sesión, renombrarla, cerrarla o reabrirla y crear una nueva.

## Secciones

- **Resumen**: el ejercicio, resultados de la sesión calculados en vivo, banco de señales y antecedentes documentados («Voces de la Frontera» y el informe Signal Studio de la UCAT). Los antecedentes están separados de los resultados de la sesión.
- **Universo de señales**: 91 señales de la matriz «Foresight – Identificación de Señales Juventud de Fronteras» (se excluye la fila marcada EJEMPLO). Búsqueda, vista por clúster o por fila del Excel y texto completo de cada señal.
- **1 · Clasificación**: grupos, relator/a, votos con + y −, resultados ordenados, notas de discusión (cualquiera escribe y, al pulsar Enter, la nota queda como nota adhesiva), cambios de agrupación y señales nuevas.
- **2 · Trascendencia**: a la izquierda, la rueda de futuros grande, con el clúster elegido (o varios fusionados) en el centro y las ideas como notas adhesivas. Al tocar una nota se lee completa y los relatores pueden editarla o borrarla. A la derecha está el espacio para escribir en cada anillo (Venezuela y el Táchira en 2050, las juventudes tachirenses en 2050 y lo que hay que hacer desde hoy): cualquiera escribe, pulsa Enter y la idea aparece en la rueda. Hay varias ruedas por grupo y un temporizador compartido.
- **3 · Plenaria**: síntesis de todos los grupos, con las notas completas como notas adhesivas, y descargas en CSV, Markdown y JSON (respaldo completo).

## Datos y trazabilidad

- `data/senales.json`: banco de señales y clústeres incrustado en la página.
- `data/asignacion_senales.csv`: tabla revisable con el identificador, la fila del Excel, el clúster y el tipo de asignación de cada señal.
- El identificador `S###` coincide con la fila del Excel original; por ejemplo, `S006` corresponde a la fila 6.
- La matriz no trae una columna de clúster. Por eso, la ubicación de cada señal es una **agrupación temática propuesta y revisable**. Solo 8 señales tienen una correspondencia explícita en el informe Signal Studio.
- «Relación con el tema» se muestra tal como la escribió el participante. No es una implicación hacia 2050.
- Los nombres de los 16 clústeres provienen de «Voces de la Frontera».

## Base de datos (Supabase)

`supabase/schema.sql` crea las tablas `grupos`, `notas`, `votos` y `senales`, las políticas RLS y la publicación en tiempo real.

| Acción | Quién (validado en la base de datos) |
|---|---|
| Leer el tablero | Todos |
| Agregar ideas en la rueda y notas de discusión | Todos |
| Crear, editar o borrar grupos; elegir y fusionar clústeres; gestionar ruedas; temporizador | Relatores |
| Registrar o quitar votos; señales nuevas | Relatores |
| Editar o borrar notas | Relatores |

El código de relatores **no está en el repositorio**. Se guarda como hash bcrypt en `private.ajustes`. La página lo envía en la cabecera `x-relator` y la función `public.es_relator()` lo valida.

Para cambiar el código hay dos vías. La primera es el editor SQL de Supabase:

```sql
select private.fijar_codigo('NUEVO-CODIGO');
```

La segunda es la API, enviando el código actual en la cabecera `x-relator`:

```
POST /rest/v1/rpc/cambiar_codigo   {"nuevo": "NUEVO-CODIGO"}
```

El código debe tener al menos 10 caracteres y no distingue mayúsculas de minúsculas.

## Publicar en Vercel

1. En vercel.com, elige **Add New… → Project** e importa `PeterIbarra/horizontes-2050-tachira`.
2. En Framework Preset, selecciona **Other**. No hace falta comando de build; la salida es la raíz.
3. Pulsa **Deploy**. Cada cambio que se suba a `main` se publica automáticamente.

La URL y la clave *publishable* de Supabase están en `index.html` (`window.TABLERO_CONFIG`). Esa clave puede ser pública: los permisos los imponen las políticas RLS. Nunca se debe subir la clave *secret* ni el código de relatores.

## Aviso

Lo que se escribe en el tablero lo puede leer cualquiera que tenga el enlace. No escribas datos personales.

PNUD Venezuela.
