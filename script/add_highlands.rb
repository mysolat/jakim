# frozen_string_literal: true

# Add the places that no district polygon gives their JAKIM zone, as circles
# around them, and write data/jakim.geojson. Most are highlands. A circle that is
# already in the file stays as it is. Run from the repo root, after
# script/split_districts.rb:
#
#   ruby script/add_highlands.rb
#
# The circles are an estimate, not JAKIM's borders: see data/SOURCES.md.
# Needs npx.

require "json"
require "open3"
require "tmpdir"

GEOJSON = File.expand_path("../data/jakim.geojson", __dir__)
MAPSHAPER = %w[npx --yes mapshaper@0.6.102].freeze
KM_PER_DEGREE = 111.195
SIDES = 48

# `km` is the radius. A circle stops at the state border, except within
# `across_km` of a summit that stands on the border. `on_land` also stops it at
# the country's border and the coast, for a place near Indonesia or the sea.
HIGHLANDS = [
  { id: "genting-highlands", name: "Genting Highlands", code: "PHG06", state: "PHG",
    circles: [ { lat: 3.42368, lng: 101.79340, km: 4.5, across_km: 2 } ] },
  { id: "bukit-fraser", name: "Bukit Fraser", code: "PHG06", state: "PHG",
    circles: [ { lat: 3.71188, lng: 101.73622, km: 3, across_km: 1.5 } ] },
  { id: "bukit-tinggi", name: "Bukit Tinggi", code: "PHG05", state: "PHG",
    circles: [ { lat: 3.35053, lng: 101.79067, km: 3 },     # Genting Sempah
               { lat: 3.33174, lng: 101.85763, km: 3 },     # Janda Baik
               { lat: 3.34897, lng: 101.82126, km: 3 },     # Bukit Tinggi village
               { lat: 3.40151, lng: 101.83950, km: 2.5 } ] }, # Bukit Tinggi resort
  { id: "bukit-larut", name: "Bukit Larut", code: "PRK07", state: "PRK",
    circles: [ { lat: 4.86187, lng: 100.79305, km: 1.5 } ] },
  { id: "gunung-jerai", name: "Gunung Jerai", code: "KDH07", state: "KDH",
    circles: [ { lat: 5.78713, lng: 100.43474, km: 1.5 } ] },
  { id: "gunung-kinabalu", name: "Gunung Kinabalu", code: "SBH06", state: "SBH",
    circles: [ { lat: 6.07507, lng: 116.55870, km: 3 } ] },
  { id: "bario", name: "Bario", code: "SWK01", state: "SWK", on_land: true,
    circles: [ { lat: 3.74792, lng: 115.46037, km: 15 } ] },
  { id: "bakelalan", name: "Bakelalan", code: "SWK01", state: "SWK", on_land: true,
    circles: [ { lat: 3.97763, lng: 115.61952, km: 5 } ] },
  { id: "merapok", name: "Merapok", code: "SWK02", state: "SWK", on_land: true,
    circles: [ { lat: 4.95689, lng: 115.50638, km: 3 } ] },
  { id: "igan", name: "Igan", code: "SWK08", state: "SWK", on_land: true,
    circles: [ { lat: 2.82399, lng: 111.71090, km: 2 } ] },
  { id: "meludam", name: "Meludam", code: "SWK11", state: "SWK", on_land: true,
    circles: [ { lat: 1.47655, lng: 111.21334, km: 5 } ] }
].freeze

def mapshaper(*args)
  out, status = Open3.capture2e(*MAPSHAPER, *args)
  abort "mapshaper failed: #{out}" unless status.success?
end

# Kilometres east and north of a circle's centre.
def offset(from, to)
  [ (to[:lng] - from[:lng]) * KM_PER_DEGREE * Math.cos(from[:lat] * Math::PI / 180),
    (to[:lat] - from[:lat]) * KM_PER_DEGREE ]
end

# The part of a convex ring that is nearer to its centre, (0, 0), than to `rival`.
def nearer_side(ring, rival)
  limit = (rival[0]**2 + rival[1]**2) / 2.0
  depth = ->(point) { limit - point[0] * rival[0] - point[1] * rival[1] }
  ring.each_with_index.flat_map do |a, i|
    b = ring[(i + 1) % ring.size]
    da, db = depth.(a), depth.(b)
    kept = da >= 0 ? [ a ] : []
    next kept if (da >= 0) == (db >= 0)

    t = da / (da - db)
    kept << [ a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]) ]
  end
end

# A circle as a GeoJSON polygon. Where circles of two zones overlap, each point
# belongs to the nearer centre.
def polygon(circle, km, rivals)
  ring = Array.new(SIDES) do |i|
    angle = -2 * Math::PI * i / SIDES
    [ km * Math.cos(angle), km * Math.sin(angle) ]
  end
  rivals.each { |rival| ring = nearer_side(ring, offset(circle, rival)) }
  points = ring.map do |east, north|
    [ (circle[:lng] + east / KM_PER_DEGREE / Math.cos(circle[:lat] * Math::PI / 180)).round(5),
      (circle[:lat] + north / KM_PER_DEGREE).round(5) ]
  end
  [ points + [ points.first ] ]
end

def write(path, features)
  File.write(path, JSON.generate("type" => "FeatureCollection", "features" => features))
end

def feature(polygons)
  { "type" => "Feature", "properties" => {}, "geometry" => { "type" => "MultiPolygon", "coordinates" => polygons } }
end

def read_geometry(path)
  json = JSON.parse(File.read(path))
  found = json["features"]&.map { |f| f["geometry"] } || json["geometries"]
  polygons = found.flat_map { |g| g["type"] == "Polygon" ? [ g["coordinates"] ] : g["coordinates"] }
  { "type" => "MultiPolygon",
    "coordinates" => polygons.map { |rings| rings.map { |ring| ring.map { |point| point.map { |n| n.round(5) } } } } }
end

data = JSON.parse(File.read(GEOJSON))
present = data["features"].map { |f| f["id"] }
missing = HIGHLANDS.reject { |zone| present.include?(zone[:id]) }
abort "Every circle is already there" if missing.empty?

added = Dir.mktmpdir do |dir|
  missing.map do |zone|
    whole, own, others, inside, across, result = %w[whole own others inside across result].map { |n| File.join(dir, "#{zone[:id]}-#{n}.geojson") }
    rivals = HIGHLANDS.reject { |other| other[:code] == zone[:code] }.flat_map { |other| other[:circles] }
    overlapping = ->(circle) { rivals.select { |rival| Math.hypot(*offset(circle, rival)) < circle[:km] + rival[:km] } }

    write(whole, [ feature(zone[:circles].map { |circle| polygon(circle, circle[:km], overlapping.(circle)) }) ])
    in_state, elsewhere = data["features"].partition { |f| f["properties"]["state"] == zone[:state] }
    write(own, in_state)
    write(others, elsewhere)
    border = zone[:on_land] ? [ "-clip", own ] : [ "-erase", others ]
    mapshaper(whole, "-dissolve2", *border, "-o", inside)

    summits = zone[:circles].select { |circle| circle[:across_km] }
    if summits.any?
      write(across, summits.map { |circle| feature([ polygon(circle, circle[:across_km], overlapping.(circle)) ]) })
      mapshaper("-i", inside, across, "combine-files", "-merge-layers", "force", "-dissolve2", "-o", result)
    else
      result = inside
    end

    code_state = in_state.first["properties"]["code_state"]
    { "type" => "Feature", "id" => zone[:id],
      "properties" => { "name" => zone[:name], "code_state" => code_state, "state" => zone[:state], "jakim_code" => zone[:code] },
      "geometry" => read_geometry(result) }
  end
end

# First in the file: Zone.detect must find a circle before the district around it.
data["features"].unshift(*added)
File.write(GEOJSON, JSON.generate(data))
added.each { |f| puts "#{f["properties"]["jakim_code"]} #{f["properties"]["name"]}: #{f["geometry"]["coordinates"].size} polygon(s)" }
