# Plantillas de Roadway (Mason)

Generan código con las convenciones del proyecto: capas `domain` / `data` /
`presentation` por feature, casos de uso con parámetros nombrados privados,
inyección con `sl` (get_it), cubits con **una sola clase de estado** (enum de
estado + `copyWith` con `ValueGetter`), sin imports de Flutter en los cubits
(`bloc lint`), y tests con `blocTest`.

## Instalar (una vez por equipo)

```sh
fvm dart pub global activate mason_cli
mason get          # desde roadway/, lee mason.yaml
```

## Uso

Desde `roadway/` (las rutas que genera son relativas a la raíz del proyecto).

### `feature`: una feature completa

```sh
mason make feature
# o sin preguntas:
mason make feature --name "fuel stops" --entity "fuel stop" \
  --title "Paradas de combustible" --source roadway_api --usecase true
```

Crea en `lib/src/features/<name>/`:

- `domain/entity/<entity>.dart`: entidad `Equatable`.
- `domain/repository/<name>_repository.dart`: contrato + `<Name>Failure`.
- `domain/usecase/<name>_usecase.dart`: si `--usecase true`.
- `data/repository/`: `roadway_api_…` (HTTP con JWT de Appwrite contra
  `/api/<name>`) o `memory_…` (datos de muestra), según `--source`.
- `presentation/cubit/`: cubit + estado (`loading` / `ready` / `failure`,
  refresco sin perder la lista).
- `presentation/page/<name>_page.dart`: lista con reintento y
  pull-to-refresh.
- `presentation/injection/injection_container.dart`:
  `initialize<Name>Dependencies()`.
- `test/features/<name>/<name>_cubit_test.dart`: `blocTest` de carga, error
  y refresco fallido.

Y registra la feature en `lib/injection_container.dart`. Queda a mano
enlazar la página en el router si es una pantalla nueva.

### `cubit`: un cubit en una feature existente

```sh
mason make cubit --feature trips --name "trip filter"
```

### `page`: una página en una feature existente

```sh
mason make page --feature trips --name "trip detail" \
  --title "Detalle del viaje" --cubit "trip filter"   # --cubit "" sin cubit
```

## Después de generar

```sh
fvm dart analyze lib test
fvm flutter test test/features/<name>
fvm dart run bloc_tools:bloc lint .
```

## Cambiar una plantilla

Los archivos están en `bricks/<brick>/__brick__/` (sintaxis Mustache,
`{{name.pascalCase()}}`, etc.) y los hooks en `bricks/<brick>/hooks/`. Tras
editarlas: `mason get`.
