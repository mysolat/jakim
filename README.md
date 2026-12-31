# Jakim

Ruby client for Malaysia's JAKIM [e-Solat](https://www.e-solat.gov.my) prayer times service, built on [Flexirest](https://github.com/andyjeffries/flexirest). Ships the full zone dataset, hijri calendar helpers, and zone-boundary polygons for GPS detection.

## Installation

The gem lives on the private Geminabox at `https://rubygems.labs.my`, not on rubygems.org. Every read needs a login.

```ruby
source "https://rubygems.labs.my" do
  gem "jakim", "~> 0.9"
end
```

Give Bundler the login once per machine:

```
bundle config set --global rubygems.labs.my user:password
```

In CI and Docker, set `BUNDLE_RUBYGEMS__LABS__MY=user:password` instead. Use a read-only login, never the admin account.

## Usage

### Prayer times (`Jakim::PrayerTime`)

```ruby
Jakim::PrayerTime.daily(zone: "WLY01")                         # today's prayer times
Jakim::PrayerTime.monthly(zone: "SGR01", month: 2, year: 2025) # every day of a month
Jakim::PrayerTime.yearly(zone: "JHR01", year: 2027)            # every day of a year
Jakim::PrayerTime.weekly(zone: "JHR01", week: 5, year: 2027)   # an ISO week, Monday to Sunday
Jakim::PrayerTime.duration(zone: "JHR01", datestart: "2027-01-05", dateend: "2027-01-09") # any span inside one year
```

e-Solat's `month` and `year` periods ignore the year and answer with the current one. For any other year, `monthly` and `yearly` send `period=duration` instead, which honours the year. The current year is taken from Malaysian time.

`weekly` always uses `duration`. `year` is the ISO week year, so week 53 of 2026 runs from 28 December 2026 to 3 January 2027. The gem joins the two years, and leaves out a half that is not published. A week the year does not have raises `Date::Error`.

Leave out `year`, `month` or `week` to get the current one.

- **Years held:** on 2026-12-26 e-Solat had rows for 2023 to 2027 and none for 2028.
- **No rows:** `status` is `"NO_RECORD!"` and `prayerTime` is an object, not a list. Check the status before you read the rows.
- **Span over a new year:** e-Solat answers 500. Ask for each year on its own.
- **Differences:** a `duration` answer has no `bearing`, its `periodType` is `"duration"`, and Flexirest does not cache it.

Results are Flexirest objects mirroring the e-Solat JSON (`result.prayerTime`, `result.status`, ...). Zone codes are upcased automatically. Answers for the current year carry an `Expires` header (`result._headers["Expires"]`) computed from the requested period — end of day for `daily`, end of the requested month/year for `monthly`/`yearly` — useful for HTTP caching. `Expires` is in Malaysian time. An empty answer, or a `daily` answer for another day, gets no `Expires` from the gem. Answers for another year keep e-Solat's own headers.

A browser `User-Agent` is sent on every request; e-Solat blocks default HTTP clients.

### Zones and locations (`Jakim::Location`)

All 221 JAKIM sub-locations with state, zone code, and coordinates — no network calls.

```ruby
Jakim::Location.all                        # every row, string keys
Jakim::Location.codes                      # unique zone codes: ["JHR01", ..., "WLY02"]
Jakim::Location.zone("JHR01")              # one merged row per zone ("Pulau Aur, Pemanggil")
Jakim::Location.find_by_name("kuala-lumpur") # slug or state name => "WLY01"
Jakim::Location.valid_name?("atlantis")    # => false

Jakim::Location.nearest_zone(3.139, 101.686)
# => ["WLY01", 11.84] (zone code, distance in km to nearest zone centroid)

Jakim::Location.nearest_in_zone("SGR03", 3.07, 101.49)
# => { "state" => "Selangor", "code" => "SGR03", "location" => "Shah Alam", ... }

Jakim::Location.find_in_zone("SGR03", "shah alam")
# => the same row; nil when the name belongs to another zone or names no
#    sub-location at all (a state label, say)
```

`nearest_zone` returns `nil` for invalid coordinates. It compares averages of towns, so it can name a neighbour near a border. Use `Jakim::Zone.nearest` to find a zone.

`nearest_in_zone` answers the other half of "where am I": a zone code covers several towns at once — SGR03 holds Petaling and Shah Alam — so a resolved zone still needs a name. Pair it with `Jakim::Zone.detect`, whose polygons are administrative *districts*: Shah Alam has none of its own and sits inside Petaling, so a coordinate there detects as `"Petaling"` until `nearest_in_zone` re-labels it.

JAKIM reused zone codes on 1 January 2027: SGR03 was Klang and is now Petaling. Pass a zone saved before then through `current_zone` with its town. A saved code without a town is ambiguous, so ask again.

```ruby
Jakim::Location.current_zone("SGR03", "Klang") # => "SGR08"
```

### GPS zone detection (`Jakim::Zone`)

Point-in-polygon detection against the bundled zone boundary GeoJSON — accurate near zone borders where `nearest_zone`'s centroid heuristic can pick a neighbour. Polygons are districts, except where JAKIM divides one between two zones, and circles around its highland places. The circles are an estimate. See `data/SOURCES.md`.

```ruby
Jakim::Zone.detect(3.139003, 101.686855)
# => { "code" => "WLY01", "name" => "W.P. Kuala Lumpur", "state" => "KUL" }

Jakim::Zone.detect(0.0, 90.0)   # outside Malaysia
# => nil

# The zone at the point, or the one with the nearest boundary
Jakim::Zone.nearest(2.60, 101.68)
# => { "code" => "SGR05", "name" => "Sepang", "state" => "SGR", "distance_km" => 0.93 }

Jakim::Zone.geojson_path        # path to the bundled jakim.geojson (~0.8 MB)
```

`nearest` returns `detect`'s answer plus `distance_km`, which is `0.0` inside a polygon. It has no cutoff, so a point in another country still gets a zone. It returns `nil` for invalid coordinates. `Zone.nearest` never answers with a zone that has no polygon: KDH07, PHG05, PRK07, SBH06, SWK01 and SWK02.

String coordinates (e.g. request params) are accepted. Recommended pattern: call `Zone.nearest`, reject a distance over your own limit, then name the place with `Jakim::Location.nearest_in_zone`. The polygon properties carry names and states of their own (`"W.P. Kuala Lumpur"`, `"KUL"`) that appear nowhere in `Location.all`, so re-labelling also keeps detection speaking the same vocabulary as the location list.

### Hijri calendar (`Jakim::Calendar`)

Helpers over the raw JAKIM feeds. Methods return raw JAKIM day hashes (string keys) — reshape for your UI as needed.

```ruby
Jakim::Calendar.hijri_month(zone: "WLY01", hijri_year: 1447, hijri_month: 7)
# => all days of Rejab 1447, deduped and sorted, even when the month
#    spans two gregorian years (fetches both yearly feeds)

Jakim::Calendar.today_hijri(zone: "WLY01")  # => [1448, 1]
Jakim::Calendar.parse_hijri("1447-08-16")   # => [1447, 8]

Jakim::Calendar.islamic_events              # peristiwa penting
# => { "event" => [...] }
```

## Errors

The gem raises on network/API failures — rescue at your application boundary. `Jakim::Location` and `Jakim::Zone` are pure data (no network); they return `nil` for invalid input instead of raising.

## Development

```
bundle install
bundle exec rspec
bin/ci              # every check: run it before each merge
```

## Release

1. Bump `VERSION` in `lib/jakim/version.rb` and commit.
2. Run `bin/release`. It runs `bin/ci`, builds `pkg/jakim-<version>.gem`, pushes it with `gem inabox`, and tags `v<version>`.
3. Push the tag: `git push origin v<version>`.
4. In solat.my, run `bundle update jakim`. The Gemfile pin `~> 0.9` accepts any 0.x from 0.9 up. Version 1.0 needs the pin changed.

`gem inabox` reads the host and the admin login from `~/.gem/geminabox`. Run `gem install geminabox` and `gem inabox --configure` once per machine. The read-only login cannot push. Geminabox answers 409 when the version is already on the server.

## License

MIT
