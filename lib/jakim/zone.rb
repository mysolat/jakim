# frozen_string_literal: true

require "json"

module Jakim
  # GPS -> JAKIM zone resolution via point-in-polygon against the zone
  # boundary MultiPolygons bundled in data/jakim.geojson. More accurate near
  # borders than Location.nearest_zone's centroid heuristic.
  module Zone
    def self.geojson_path
      File.expand_path("../../data/jakim.geojson", __dir__)
    end

    # Returns { "code" =>, "name" =>, "state" => } for the zone containing
    # the point, or nil if no polygon contains it (outside Malaysia).
    def self.detect(latitude, longitude)
      lat = Float(latitude)
      lng = Float(longitude)

      feature = features.find { |f| in_multi_polygon?(lat, lng, polygons(f)) }
      feature && summary(feature)
    rescue ArgumentError, TypeError
      nil
    end

    # One degree of latitude, in kilometres.
    KM_PER_DEGREE = 111.195

    # The zone at the point, or the one whose boundary is nearest when no
    # polygon contains it: a beach, a jetty, a boat. The answer is detect's,
    # plus "distance_km" to that boundary, 0.0 inside a polygon.
    #
    #   Jakim::Zone.nearest(2.60, 101.68)
    #   # => { "code" => "SGR05", "name" => "Sepang", "state" => "SGR", "distance_km" => 0.93 }
    #
    # There is no cutoff: a point in another country still gets a zone, so
    # check the distance. Returns nil for invalid coordinates.
    def self.nearest(latitude, longitude)
      lat = Float(latitude)
      lng = Float(longitude)
      return nil unless lat.between?(-90, 90) && lng.between?(-180, 180)

      inside = detect(lat, lng)
      return inside.merge("distance_km" => 0.0) if inside

      # Flat-earth distance with the longitude scaled by the latitude. Exact
      # enough close to a boundary, where the order of the zones matters.
      shrink = Math.cos(lat * Math::PI / 180)
      feature, squared = features
        .map { |f| [f, polygons(f).flatten(1).map { |ring| squared_distance(lat, lng, shrink, ring) }.min] }
        .min_by(&:last)
      summary(feature).merge("distance_km" => (Math.sqrt(squared) * KM_PER_DEGREE).round(2))
    rescue ArgumentError, TypeError
      nil
    end

    def self.features
      @features ||= JSON.parse(File.read(geojson_path))["features"].freeze
    end
    private_class_method :features

    # The dataset mixes MultiPolygon and Polygon features.
    def self.polygons(feature)
      geometry = feature["geometry"]
      geometry["type"] == "Polygon" ? [geometry["coordinates"]] : geometry["coordinates"]
    end
    private_class_method :polygons

    def self.summary(feature)
      props = feature["properties"]
      { "code" => props["jakim_code"], "name" => props["name"], "state" => props["state"] }
    end
    private_class_method :summary

    # Squared distance in degrees from the point to the nearest side of a
    # closed ring of [lng, lat] pairs.
    def self.squared_distance(lat, lng, shrink, ring)
      ring.each_cons(2).map do |(x1, y1), (x2, y2)|
        ax = (x1 - lng) * shrink
        ay = y1 - lat
        dx = (x2 - x1) * shrink
        dy = y2 - y1
        length = dx * dx + dy * dy
        t = length.zero? ? 0.0 : (-(ax * dx + ay * dy) / length).clamp(0.0, 1.0)
        (ax + t * dx)**2 + (ay + t * dy)**2
      end.min
    end
    private_class_method :squared_distance

    def self.in_multi_polygon?(lat, lng, multi_polygon)
      multi_polygon.any? do |polygon|
        # Inside the exterior ring and not inside any hole.
        in_ring?(lat, lng, polygon[0]) && polygon[1..].none? { |hole| in_ring?(lat, lng, hole) }
      end
    end
    private_class_method :in_multi_polygon?

    # Ray-casting. ring is [lng, lat] pairs (GeoJSON coordinate order).
    def self.in_ring?(lat, lng, ring)
      inside = false
      j = ring.length - 1
      ring.each_with_index do |(xi, yi), i|
        xj, yj = ring[j]
        if (yi > lat) != (yj > lat) && lng < (xj - xi) * (lat - yi) / (yj - yi) + xi
          inside = !inside
        end
        j = i
      end
      inside
    end
    private_class_method :in_ring?
  end
end
