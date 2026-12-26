# frozen_string_literal: true

require "spec_helper"

RSpec.describe Jakim::Zone do
  describe ".geojson_path" do
    it "points at the bundled geojson" do
      expect(File).to exist(described_class.geojson_path)
      expect(File.size(described_class.geojson_path)).to be > 500_000
    end
  end

  describe ".detect" do
    it "resolves central Kuala Lumpur to WLY01 by polygon containment" do
      result = described_class.detect(3.139003, 101.686855)
      expect(result).to include("code" => "WLY01")
      expect(result["state"]).to be_a(String)
    end

    it "resolves Kota Tinggi (Johor) coordinates to a JHR zone" do
      result = described_class.detect(1.729375, 103.899227)
      expect(result["code"]).to start_with("JHR")
    end

    # JAKIM's PHG07 is Mukim Rompin, Endau and Pontian. The polygons are by
    # district, so the whole of Rompin district, Muadzam Shah included, is
    # PHG07 until mukim outlines replace it.
    it "resolves Rompin district to PHG07" do
      expect(described_class.detect(2.805810, 103.488504)).to include("code" => "PHG07", "name" => "Rompin")
    end

    it "resolves Bukit Mabong, split out of Kapit district, to SWK04 like Kapit" do
      feature = JSON.parse(File.read(File.expand_path("../../data/jakim.geojson", __dir__)))["features"]
        .find { |f| f["properties"]["name"] == "Bukit Mabong" }
      expect(feature["properties"]["jakim_code"]).to eq("SWK04")
    end

    it "returns nil for open ocean far from Malaysia" do
      expect(described_class.detect(0.0, 90.0)).to be_nil
    end

    it "returns nil for invalid input" do
      expect(described_class.detect("abc", nil)).to be_nil
    end

    it "accepts string coordinates (as delivered by request params)" do
      result = described_class.detect("3.139003", "101.686855")
      expect(result["code"]).to eq("WLY01")
    end
  end

  describe ".nearest" do
    it "answers like detect, at distance 0.0, inside a polygon" do
      expect(described_class.nearest(3.139003, 101.686855))
        .to eq(described_class.detect(3.139003, 101.686855).merge("distance_km" => 0.0))
    end

    it "gives Bagan Lalang beach the zone across the nearest boundary" do
      result = described_class.nearest(2.60, 101.68)
      expect(result).to include("code" => "SGR01")
      expect(result["distance_km"]).to be_within(0.05).of(0.93)
    end

    it "keeps a point just off Semporna in SBH03" do
      result = described_class.nearest(4.479391, 118.611545)
      expect(result).to include("code" => "SBH03")
      expect(result["distance_km"]).to be < 1
    end

    it "keeps a point just off Tawau in SBH04" do
      result = described_class.nearest(4.244651, 117.891186)
      expect(result).to include("code" => "SBH04")
      expect(result["distance_km"]).to be < 1
    end

    it "accepts string coordinates" do
      expect(described_class.nearest("2.60", "101.68")).to eq(described_class.nearest(2.60, 101.68))
    end

    it "reports a long distance for a point far from Malaysia" do
      expect(described_class.nearest(0.0, 90.0)["distance_km"]).to be > 1000
    end

    it "returns nil for invalid coordinates" do
      [ [ "abc", nil ], [ Float::NAN, 1.0 ], [ "1e999", 1.0 ], [ 900, 900 ] ].each do |lat, lng|
        expect(described_class.nearest(lat, lng)).to be_nil, "#{lat.inspect}, #{lng.inspect}"
      end
    end
  end
end
