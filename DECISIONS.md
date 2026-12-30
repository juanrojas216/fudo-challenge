# Decisiones de diseño

Cada decisión incluye qué costo tiene y cuándo convendría revisarla.

## Framework: Sinatra

Los mismos tres endpoints, con respuestas `404` y `405` en JSON, se implementaron en Rack puro, Roda y Sinatra. Se midió solo la capa HTTP, sin base de datos ni autenticación.

| Variante | Requests/s | p50 | p99 | Arranque | Memoria | Gemas extra | Líneas |
|---|---|---|---|---|---|---|---|
| Rack | 13.197 | 0,37 ms | 0,82 ms | 149 ms | 39 MB | 0 | 27 |
| Roda | 12.049 | 0,41 ms | 0,90 ms | 163 ms | 39 MB | 1 | 23 |
| Sinatra | 6.415 | 0,73 ms | 2,06 ms | 202 ms | 43 MB | 7 | 25 |

Mediana de cinco corridas intercaladas de 3 segundos sobre `GET /products`, con 5 conexiones. Puma usó un proceso y cinco threads, en Ruby 4.1 y un Ryzen 7 7730U, con el servidor y el generador de carga en núcleos distintos. "Gemas extra" son las que se necesitan además de Rack y Puma. Para reproducirlo:

```sh
docker build -t fudo-benchmark benchmark
docker run --rm fudo-benchmark
```

**Sinatra es la más lenta y se eligió igual.** Atiende la mitad de requests que Rack puro, pero eso equivale a unos 0,08 ms más por request. Un login tarda unos 160 ms solo en bcrypt. A cambio, las rutas usan el estilo más conocido en Ruby después de Rails, y no hay que mantener un router propio.

**Costo:** más dependencias, y las respuestas `405` necesitan un método auxiliar.

**Revisar si** la capa HTTP pasa a ser el cuello de botella. Roda sería la primera candidata: es casi tan rápida como Rack puro y tiene menos código. Solo cambiaría `app/api.rb`, porque el resto son middlewares de Rack o clases comunes de Ruby.

## Primero gemas, al final código propio

El orden de preferencia es: lo que Rack ya incluye, después una gema mantenida y, por último, código propio.

| Necesidad | Lo resuelve |
|---|---|
| Compresión | `Rack::Deflater` |
| Archivos estáticos y sus headers de caché | `Rack::Static` |
| Logs de requests | `Rack::CommonLogger` |
| Firmar y verificar tokens | `jwt` |
| Hashear contraseñas | `bcrypt` |
| Consultas, migraciones y pool de conexiones | `sequel` |

Qué se escribió a mano, y por qué:

| Componente | Alternativa | Motivo |
|---|---|---|
| `Authentication` | `rack-jwt` | Requiere `jwt` 2, y este proyecto usa la versión 3. Su última versión es de 2023 |
| `JsonBody` | `Rack::JSONBodyParser`, de `rack-contrib` | Ignora el body si el content type no es JSON, y sus errores tienen otro formato |
| `Worker` | `sidekiq` | Requiere Redis, demasiada infraestructura para un solo tipo de job |
| `Worker` | `solid_queue` | Depende de Active Record, Active Job y Railties |
| `ErrorHandler` | Ninguna | Traduce los errores de esta aplicación a su propio formato |

## Creación asíncrona: una tabla de jobs

`POST /products` guarda un job que vence en cinco segundos, y un thread dentro del proceso web busca jobs vencidos cada medio segundo.

- **Los jobs pendientes sobreviven a un reinicio**, a diferencia de una cola en memoria o un thread en espera.
- **Sin productos duplicados ni perdidos:** crear el producto y completar el job ocurren en una sola transacción.
- **`202 Accepted` y no `201 Created`:** el producto todavía no existe. El header `Location` apunta al job.

**Costo:** los productos aparecen entre 5 y 5,5 segundos después, y los jobs que fallan se reintentan en cada vuelta, sin límite.

## Base de datos: SQLite

Se permitía guardar en memoria, pero se perderían los productos y los jobs pendientes en cada reinicio. SQLite lo evita sin levantar otro servicio. Usa write-ahead logging, así la API puede leer mientras el worker escribe.

Esperar a que se libere la base no debe frenar a los demás threads de Ruby. La espera por defecto de Sequel sí lo hace: con carga sostenida, un request que esperaba al worker también le impedía liberar la base, lo que causó pausas de hasta 10 segundos y algunas respuestas `500`. `config/database.rb` usa una espera que deja correr a los otros threads. La misma prueba de carga (10 conexiones durante 20 segundos) completó después 22.199 requests sin errores, y cada job creó exactamente un producto.

**Costo:** una sola escritura a la vez, y una sola máquina.

**Sequel y no Active Record:** los dos escapan los valores y tienen migraciones. Active Record funciona sin Rails, pero trae más de lo que necesitan tres tablas chicas.

## Tokens: JWT

Cualquier proceso puede verificar un JWT solo con el secret, sin una consulta ni una tabla de sesiones. Un token opaco guardado en la base también era una buena opción: es más simple y se puede revocar al instante, pero cada request necesitaría una consulta.

**Costo:** un token robado sirve hasta que vence.

**Revisar si** los usuarios necesitan cerrar sesión, o hay que cerrar sesiones de forma remota.

## Caché

- **`openapi.yaml`** usa `no-store`. `no-cache` permitiría que los clientes guarden una copia, siempre que la revaliden.
- **`AUTHORS`** usa `public, max-age=86400`.
- **Sin `Rack::ETag` para los productos:** ahorra ancho de banda, pero la consulta y el JSON se generan igual en cada request.

## Seguridad

- **SQL injection:** todas las consultas las arma Sequel, que escapa los valores. Nunca se arma SQL con datos del usuario, y hay tests que intentan inyectarlo por nombres, ids y usernames.
- **Contraseñas:** bcrypt es lento a propósito y le agrega un salt a cada hash. Se rechazan las de más de 72 bytes, porque bcrypt ignora el resto.
- **Usernames:** el login tarda lo mismo y responde el mismo mensaje, exista o no el usuario. El registro sí lo revela, con `409 Conflict`.
- **Tokens:** el algoritmo está fijo en HS256, así un token no puede elegir el suyo. Duran una hora porque no se pueden revocar.
- **Privado por defecto:** todas las rutas piden token, salvo el login, el registro y los dos archivos estáticos.
- **Jobs privados:** el job de otro usuario devuelve `404`, porque un `403` confirmaría que existe.

## Plan de escala

Cada paso suma complejidad, así que necesita una señal que lo justifique.

| Paso | Señal | Cambio |
|---|---|---|
| 0. Hoy | – | Un proceso, SQLite y un thread worker |
| 1. Proteger | Tráfico público | Rate limiting en login y registro, métricas, paginación, y límite de reintentos con espera creciente |
| 2. Más instancias | Un proceso está saturado, o no se aceptan caídas | PostgreSQL, varias instancias de la API detrás de un balanceador y el worker en su propio proceso |
| 3. Cola dedicada | Muchos jobs, o de varios tipos | Redis y Sidekiq |
| 4. Escalar lecturas | Las consultas saturan la base | Caché del listado de productos y, después, réplicas de lectura |

- **El paso 2** no cambia la autenticación, porque cualquier instancia puede verificar un JWT. Los workers tomarían los jobs con `FOR UPDATE SKIP LOCKED`, para que dos nunca tomen el mismo.
- **El paso 3** pierde la transacción única, porque la cola y los productos viven en sistemas distintos. Un job puede ejecutarse más de una vez, así que la creación tiene que ser idempotente: un `job_id` único en `products` rechazaría los duplicados. Una tabla outbox evitaría perder un job entre que se guarda y se encola.
- **El paso 4** acepta listados levemente desactualizados. El caché se invalidaría cuando el worker crea un producto.
