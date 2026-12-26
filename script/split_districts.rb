# frozen_string_literal: true

# Split the districts that JAKIM divides between two prayer zones, and write
# data/jakim.geojson. Run once per new source file, from the repo root:
#
#   ruby script/split_districts.rb <mukim.geojson> <dun.geojson>
#
# The sources and their licenses are in data/SOURCES.md. Needs npx.

require "json"
require "open3"
require "tmpdir"

GEOJSON = File.expand_path("../data/jakim.geojson", __dir__)
MAPSHAPER = %w[npx --yes mapshaper@0.6.102].freeze

# `area` is cut out of `district` and becomes a feature of its own. Each side
# gets the zone JAKIM's list gives it.
SPLITS = [
  { district: "Rompin", rest: "PHG07", id: "keratong", name: "Keratong", code: "PHG02", source: :mukim,
    area: [ "MUKIM KERATONG", "BANDAR MUADZAM SHAH I", "BANDAR MUADZAM SHAH II" ] },
  { district: "Gua Musang", rest: "KTN02", id: "chiku", name: "Chiku", code: "KTN01", source: :mukim,
    area: [ "MUKIM RELAI" ] },
  { district: "Kinabatangan", rest: "SBH01", id: "kuamut", name: "Kuamut", code: "SBH02", source: :dun,
    area: [ "N.57 Kuamut" ] }
].freeze

def mapshaper(*args)
  out, status = Open3.capture2e(*MAPSHAPER, *args)
  abort "mapshaper failed: #{out}" unless status.success?
end

# The polygons of a file, each as its list of rings, rounded like the dataset.
def polygons(path)
  json = JSON.parse(File.read(path))
  geometries = json["features"]&.map { |f| f["geometry"] } || json["geometries"]
  geometries.flat_map { |g| g["type"] == "Polygon" ? [ g["coordinates"] ] : g["coordinates"] }
    .map { |rings| rings.map { |ring| ring.map { |point| point.map { |n| n.round(5) } }.chunk_while { |a, b| a == b }.map(&:first) } }
    .map { |rings| rings.select { |ring| ring.size >= 4 } }.reject(&:empty?)
end

def size(rings)
  rings.first.each_cons(2).sum { |(x1, y1), (x2, y2)| x1 * y2 - x2 * y1 }.abs
end

mukim, dun = ARGV
abort "Usage: ruby script/split_districts.rb <mukim.geojson> <dun.geojson>" unless mukim && dun

data = JSON.parse(File.read(GEOJSON))
Dir.mktmpdir do |dir|
  SPLITS.each do |split|
    abort "#{split[:name]} is already split" if data["features"].any? { |f| f["id"] == split[:id] }

    index = data["features"].index { |f| f["properties"]["name"] == split[:district] }
    district = data["features"][index]
    whole, cutter, cut, rest = %w[whole cutter cut rest].map { |n| File.join(dir, "#{split[:id]}-#{n}.geojson") }
    File.write(whole, JSON.generate("type" => "FeatureCollection", "features" => [ district ]))

    source, field, simplify = split[:source] == :mukim ? [ mukim, "shapeName", %w[-simplify 10% keep-shapes] ] : [ dun, "dun", [] ]
    mapshaper(source, "-filter", "#{split[:area].to_json}.includes(#{field})", "-dissolve", *simplify, "-o", cutter)
    mapshaper(whole, "-clip", cutter, "-o", cut)
    mapshaper(whole, "-erase", cutter, "-o", rest)

    # The two sources draw the outer border a little differently, which leaves
    # slivers of the rest along the cut area. A piece of the rest that touches
    # the cut area belongs to it, except the main piece. Islands stay.
    inside = polygons(cut)
    main, *others = polygons(rest).sort_by { |rings| -size(rings) }
    border = inside.flatten(2).to_h { |point| [ point, true ] }
    slivers, islands = others.partition { |rings| rings.first.any? { |point| border[point] } }

    district["properties"]["jakim_code"] = split[:rest]
    district["geometry"] = { "type" => "MultiPolygon", "coordinates" => [ main, *islands ] }
    data["features"].insert(index + 1,
      { "type" => "Feature", "id" => split[:id],
        "properties" => district["properties"].merge("name" => split[:name], "jakim_code" => split[:code]),
        "geometry" => { "type" => "MultiPolygon", "coordinates" => inside + slivers } })
    puts "#{split[:district]} #{split[:rest]} | #{split[:name]} #{split[:code]}: #{slivers.size} slivers moved, #{islands.size} islands kept"
  end
end
File.write(GEOJSON, JSON.generate(data))
