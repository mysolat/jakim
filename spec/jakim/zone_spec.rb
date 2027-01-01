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

    # JAKIM divides these districts between two zones (data/SOURCES.md).
    {
      "Kuala Rompin" => [ 2.805810, 103.488504, "PHG07", "Rompin" ],
      "Muadzam Shah" => [ 3.056192, 103.085225, "PHG02", "Keratong" ],
      "Gua Musang" => [ 4.884, 101.968, "KTN02", "Gua Musang" ],
      "Chiku" => [ 4.916993, 102.177656, "KTN01", "Chiku" ],
      "Bukit Garam" => [ 5.500122, 117.837606, "SBH01", "Kinabatangan" ],
      "Sukau" => [ 5.551318, 118.302786, "SBH01", "Kinabatangan" ],
      "Kuamut" => [ 5.22, 117.5, "SBH02", "Kuamut" ]
    }.each do |town, (lat, lng, code, name)|
      it "resolves #{town} to #{code}" do
        expect(described_class.detect(lat, lng)).to include("code" => code, "name" => name)
      end
    end

    # Zones JAKIM split or renumbered on 1 January 2027.
    {
      "Kuala Kubu Bharu" => [ 3.5636, 101.6590, "SGR01" ],
      "Batu Caves" => [ 3.2379, 101.6840, "SGR02" ],
      "Shah Alam" => [ 3.0733, 101.5185, "SGR03" ],
      "Kajang" => [ 2.9927, 101.7909, "SGR04" ],
      "KLIA" => [ 2.7433, 101.6981, "SGR05" ],
      "Sabak Bernam" => [ 3.678777, 100.990592, "SGR06" ],
      "Kuala Selangor" => [ 3.340184, 101.249762, "SGR07" ],
      "Klang" => [ 3.044917, 101.445562, "SGR08" ],
      "Banting" => [ 2.8136, 101.5019, "SGR09" ],
      "Limbang" => [ 4.755032, 115.008146, "SWK03" ],
      "Belaga" => [ 3.200278, 113.934714, "SWK04" ],
      "Miri" => [ 4.399493, 113.991383, "SWK05" ],
      "Bintulu" => [ 3.171322, 113.041907, "SWK06" ],
      "Kapit" => [ 1.995115, 112.933085, "SWK07" ],
      "Sibu" => [ 2.287284, 111.830535, "SWK08" ],
      "Sarikei" => [ 2.131703, 111.523728, "SWK09" ],
      "Sri Aman" => [ 1.237031, 111.462079, "SWK10" ],
      "Serian" => [ 1.167035, 110.566506, "SWK11" ],
      "Kuching" => [ 1.56, 110.345, "SWK12" ]
    }.each do |town, (lat, lng, code)|
      it "resolves #{town} to #{code}" do
        expect(described_class.detect(lat, lng)).to include("code" => code)
      end
    end

    # Circles around the highland places JAKIM names (data/SOURCES.md).
    {
      "Genting Highlands" => [ 3.42368, 101.79340, "PHG06", "Genting Highlands" ],
      "the mosque in Gohtong Jaya" => [ 3.402597, 101.779978, "PHG06", "Genting Highlands" ],
      "the Selangor side of the Genting summit" => [ 3.42368, 101.78890, "PHG06", "Genting Highlands" ],
      "Selangor, 3 km west of Genting" => [ 3.42368, 101.76640, "SGR01", "Hulu Selangor" ],
      "Bukit Fraser" => [ 3.71188, 101.73622, "PHG06", "Bukit Fraser" ],
      "Genting Sempah" => [ 3.35053, 101.79067, "PHG05", "Bukit Tinggi" ],
      "Janda Baik" => [ 3.331742, 101.857626, "PHG05", "Bukit Tinggi" ],
      "Bukit Tinggi village" => [ 3.34897, 101.82126, "PHG05", "Bukit Tinggi" ],
      "Bukit Tinggi resort" => [ 3.40151, 101.83950, "PHG05", "Bukit Tinggi" ],
      "Bentong town" => [ 3.522, 101.908, "PHG04", "Bentong" ],
      "Bukit Larut" => [ 4.86187, 100.79305, "PRK07", "Bukit Larut" ],
      "Taiping" => [ 4.8519, 100.7416, "PRK06", "Larut Dan Matang" ],
      "Gunung Jerai" => [ 5.78713, 100.43474, "KDH07", "Gunung Jerai" ],
      "the Jerai hill resort" => [ 5.796759, 100.435144, "KDH07", "Gunung Jerai" ],
      "Yan" => [ 5.80, 100.37, "KDH02", "Yan" ],
      "Gunung Kinabalu" => [ 6.07507, 116.55870, "SBH06", "Gunung Kinabalu" ],
      "Laban Rata" => [ 6.058977, 116.565844, "SBH06", "Gunung Kinabalu" ],
      "Kundasang" => [ 5.983, 116.576, "SBH07", "Ranau" ]
    }.each do |place, (lat, lng, code, name)|
      it "resolves #{place} to #{code}" do
        expect(described_class.detect(lat, lng)).to include("code" => code, "name" => name)
      end
    end

    # Circles around the Sarawak places JAKIM names and publishes no border for.
    {
      "Bario" => [ 3.74792, 115.46037, "SWK01", "Bario" ],
      "Pa Main, 12 km from Bario" => [ 3.6622, 115.5313, "SWK01", "Bario" ],
      "Pa Mada, 18 km from Bario" => [ 3.5954, 115.5277, "SWK05", "Miri" ],
      "Bakelalan" => [ 3.97763, 115.61952, "SWK01", "Bakelalan" ],
      "Merapok" => [ 4.95689, 115.50638, "SWK02", "Merapok" ],
      "Lawas" => [ 4.83495, 115.393738, "SWK03", "Lawas" ],
      "Igan" => [ 2.82399, 111.71090, "SWK08", "Igan" ],
      "Matu" => [ 2.695497, 111.471668, "SWK09", "Matu" ],
      "Meludam" => [ 1.47655, 111.21334, "SWK11", "Meludam" ],
      "Kampung Medang, 7 km from Meludam" => [ 1.5266, 111.2578, "SWK10", "Betong" ]
    }.each do |place, (lat, lng, code, name)|
      it "resolves #{place} to #{code}" do
        expect(described_class.detect(lat, lng)).to include("code" => code, "name" => name)
      end
    end

    it "stops the Merapok circle at the Sabah border" do
      expect(described_class.detect(4.9642, 115.5071)).to include("state" => "SBH")
    end

    it "stops the circles of Bario and Bakelalan at the Indonesian border" do
      expect(described_class.detect(3.8468, 115.6351)).to be_nil
      expect(described_class.detect(3.9777, 115.6590)).to be_nil
    end

    # 2.4 km from the Bukit Tinggi resort, and 3.3 km from Genting Highlands.
    it "gives a point in two circles the zone of the nearer centre" do
      expect(described_class.detect(3.4110, 101.8200)).to include("code" => "PHG05")
    end

    it "resolves Bukit Mabong, split out of Kapit district, to SWK07 like Kapit" do
      feature = JSON.parse(File.read(File.expand_path("../../data/jakim.geojson", __dir__)))["features"]
        .find { |f| f["properties"]["name"] == "Bukit Mabong" }
      expect(feature["properties"]["jakim_code"]).to eq("SWK07")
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
      expect(result).to include("code" => "SGR05")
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
