# Products API

[![CI](https://github.com/juanrojas216/fudo-challenge/actions/workflows/ci.yml/badge.svg)](https://github.com/juanrojas216/fudo-challenge/actions/workflows/ci.yml)

API JSON sobre Rack, con creación asíncrona de productos.

Ruby · Sinatra · Puma · SQLite · Sequel

## Cómo levantarlo

Solo hace falta Docker. Cloná el repositorio y creá la configuración:

```sh
git clone https://github.com/juanrojas216/fudo-challenge.git
cd fudo-challenge

cat > .env <<EOF
JWT_SECRET=$(openssl rand -hex 32)
EOF
```

Levantá la API en `http://localhost:9292`:

```sh
docker compose up --build
```

## Uso

En otra terminal, registrate, iniciá sesión y pedí un producto (requiere [jq](https://jqlang.org)):

```sh
curl localhost:9292/register \
  -H "Content-Type: application/json" \
  -d '{"username": "juan", "password": "change-me"}'

TOKEN=$(curl -s localhost:9292/login \
  -H "Content-Type: application/json" \
  -d '{"username": "juan", "password": "change-me"}' | jq -r .access_token)

curl -i localhost:9292/products \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"name": "Coffee"}'
```

La respuesta es `202 Accepted`, con la ruta de un job en el header `Location`. Unos cinco segundos después, el job pasa a `completed` y el producto está disponible:

```sh
curl localhost:9292/products -H "Authorization: Bearer $TOKEN"
```

| Endpoint | Descripción | Token |
|---|---|---|
| `POST /register` | Crear un usuario | No |
| `POST /login` | Obtener un token, válido por una hora | No |
| `POST /products` | Pedir la creación de un producto | Sí |
| `GET /products` | Listar los productos | Sí |
| `GET /products/:id` | Ver un producto | Sí |
| `GET /jobs/:id` | Ver el estado de una creación propia | Sí |
| `GET /openapi.yaml` | Especificación de la API, nunca se cachea | No |
| `GET /AUTHORS` | Autor, se cachea por 24 horas | No |

La especificación completa está en [`public/openapi.yaml`](public/openapi.yaml).

## Cómo funciona

Cada request pasa por una pila de middlewares de Rack, definida en [`config.ru`](config.ru), antes de llegar a las rutas de Sinatra:

```
CommonLogger → Deflater → ErrorHandler → Static → Authentication → JsonBody → Api
```

`POST /products` guarda un job que vence en cinco segundos. Un thread en segundo plano busca jobs vencidos cada medio segundo y, en una sola transacción, crea el producto y completa el job. Los jobs se guardan en SQLite, así que los pendientes sobreviven a un reinicio.

Las contraseñas se hashean con bcrypt. Los productos son compartidos entre todos los usuarios, pero solo quien pidió un producto puede ver su job.

En [`DECISIONS.md`](DECISIONS.md) están los motivos del diseño, una comparación de frameworks y un plan de escala.

## Desarrollo

Correr los tests y RuboCop:

```sh
docker compose --profile test run --rm --build test
```

Correrlos automáticamente antes de cada commit:

```sh
git config core.hooksPath .githooks
```

Para correrlos sin Docker, instalá la versión de Ruby que indica `.ruby-version` y ejecutá:

```sh
bundle install
bundle exec rake
```

## Limitaciones conocidas

- **Un solo proceso:** el worker corre dentro del proceso web. Para usar varias instancias harían falta un worker aparte y una base de datos cliente-servidor.
- **Reintentos:** un job que falla se reintenta en cada vuelta, sin límite ni espera creciente.
- **Tokens:** no se pueden revocar antes de que venzan.
- **Fuera de alcance:** paginación, rate limiting, roles, recuperación de contraseña y métricas.

## Uso de IA

Este proyecto se hizo con Claude Code, que escribió la mayor parte del código y los tests bajo mi dirección. Yo tomé las decisiones de diseño y revisé cada etapa antes de pasar a la siguiente.
