# Module `weather` (propulsé par Tenor)

## Responsabilité
Widget météo et prévisions locales (`weather`) reposant sur un **worker natif compilé en Tenor** (`modules/weather/tenor/WeatherWorker.tenor` → `modules/weather/bin/weather_worker`), interrogeant l’API publique **Open-Meteo** (zéro clé API, zéro compte) avec cache disque par profil.

## Points d’entrée
- **Worker Tenor M06** : `modules/weather/tenor/WeatherWorker.tenor`, script de compilation `modules/weather/build-tenor.sh`.
- **Contrat pur M04** : `modules/weather/Weather.js` (`preferences`, `contract.rules`, codes WMO, formatage températures/vent/jours, données démo passives Studio).
- **Service singleton M05** : `modules/weather/WeatherService.qml` (1 worker par profil, cache `weather-cache-*.json`, recherche ville `searchCity`).
- **UI Deck & Studio** : `modules/weather/WeatherIconGlyph.qml`, `widgets/WeatherWidget.qml` (3 mises en page adaptatives : Compact, Panoramique Xeneon Edge `1280×360`, Grand/Vertical), `studio/StudioWeatherProperties.qml`.

## Compilation du worker Tenor
```bash
./modules/weather/build-tenor.sh
```
*(Nécessite `tenor-sdk-2026-12-44/` et `clang` + `llvm`.)*

## Validation
- `node tests/test_weather.js`
- `node tests/test_i18n.js`
- `python3 scripts/test-qml.py lint`
