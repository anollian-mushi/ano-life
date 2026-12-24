# Weather

Source: [Open-Meteo](https://open-meteo.com/), free without a key for personal apps with no ads or
subscriptions (fewer than 10,000 requests a day). Data is CC BY 4.0, so the credit in the Weather
page must stay. AnoLife asks at most once an hour, and only while it is open.

The user picks a town. AnoLife does not use the iPhone's location; the town's position is rounded to
two decimals (about 1 km) before it is sent.

## Why the ICON model

Checked on 2026-12-24: forecasts made one day ahead, compared with airport weather reports
(METAR, from the Iowa Environmental Mesonet) from 20 October to 19 December 2026.
Airports: Dar es Salaam, Dodoma, Kilimanjaro, Mwanza.

| Model | Mean temperature error | Rainy or dry day right |
|---|---|---|
| **ICON (Germany)** | **1.1 °C** | **77%** |
| UKMO (United Kingdom) | 1.2 °C | 74% |
| ECMWF (Europe) | 1.3 °C | 69% |
| JMA (Japan) | 1.4 °C | 75% |
| Open-Meteo's own choice | 1.4 °C | 68% |
| GFS (United States) | 1.4 °C | 71% |
| Météo-France | 1.5 °C | 75% |
| GEM (Canada) | 1.7 °C | 74% |

Limits: two months of one rainy season, four places, 223 days for rain. A rainy day here is a
forecast of at least 1 mm, against any report of rain, drizzle or thunder at the airport. Other
seasons and towns can differ.

Other sources: Apple's WeatherKit needs the paid developer program. MET Norway asks for contact
details in every request and advises mobile apps to use a server. OpenWeather needs an account.
