# frozen_string_literal: true

require "spec_helper"

RSpec.describe Jakim::Location do
  describe ".data" do
    it "has 221 frozen rows with the expected keys" do
      expect(described_class.data.size).to eq(221)
      expect(described_class.data).to be_frozen
      expect(described_class.data).to all(be_frozen)
      expect(described_class.data.first.keys).to contain_exactly(:state, :code, :location, :latitude, :longitude)
    end
  end

  describe ".all" do
    it "returns string-keyed rows, built once and frozen" do
      row = described_class.all.first
      expect(row["code"]).to eq("JHR01")
      expect(described_class.all).to be_frozen.and all(be_frozen)
      expect(described_class.all).to equal(described_class.all)
    end
  end

  describe "coordinates" do
    # Towns whose point is outside their own zone's polygons, for a known
    # reason: a highland zone with no polygon, a zone that splits a district,
    # or a point just off the simplified coastline. Any other town here is a
    # wrong point or a wrong zone code.
    let(:known_outside) do
      {
        "JHR03" => [ "Pontian" ],
        "JHR04" => [ "Gemas" ],
        "KDH05" => [ "Bandar Baharu" ],
        "SBH02" => [ "Sandakan Barat" ],
        "SBH03" => [ "Semporna", "Tawau Timur" ],
        "SBH04" => [ "Bandar Tawau" ],
        "SWK01" => [ "Bario", "Bakelalan" ],
        "SWK02" => [ "Merapok" ],
        "SWK08" => [ "Igan" ],
        "SWK09" => [ "Rajang" ],
        "SWK11" => [ "Meludam" ]
      }
    end

    it "puts every other town inside its own zone" do
      outside = described_class.all.reject do |row|
        Jakim::Zone.detect(row["latitude"], row["longitude"])&.fetch("code") == row["code"]
      end

      expect(outside.group_by { |row| row["code"] }.transform_values { |rows| rows.map { |row| row["location"] } })
        .to match(known_outside.transform_values { |names| match_array(names) })
    end

    it "gives no two towns the same point" do
      points = described_class.all.map { |row| row.values_at("latitude", "longitude") }
      expect(points.uniq.size).to eq(points.size)
    end

    it "keeps Temanggong in Kinabatangan district, like its SBH01 neighbours" do
      row = described_class.find_in_zone("SBH01", "Temanggong")
      expect(Jakim::Zone.detect(row["latitude"], row["longitude"])).to include("name" => "Kinabatangan")
    end

    it "tells Dungun from Kemaman" do
      expect(described_class.nearest_in_zone("TRG04", 4.7566, 103.42)["location"]).to eq("Dungun")
      expect(described_class.nearest_in_zone("TRG04", 4.2333, 103.42)["location"]).to eq("Kemaman")
    end
  end

  describe ".zone" do
    it "merges sub-locations sharing a code into one row" do
      zone = described_class.zone("JHR01")
      expect(zone["code"]).to eq("JHR01")
      expect(zone["location"]).to include("Pulau Aur").and include("Pemanggil")
    end

    it "returns a row with empty location for an unknown code" do
      expect(described_class.zone("XXX99")["location"]).to eq("")
    end
  end

  describe ".find_by_name" do
    it "resolves a location slug" do
      expect(described_class.find_by_name("kuala-lumpur")).to eq("WLY01")
    end

    it "resolves a state name" do
      expect(described_class.find_by_name("Labuan")).to eq("WLY02")
    end

    it "returns nil for an unknown slug" do
      expect(described_class.find_by_name("atlantis")).to be_nil
    end
  end

  describe ".valid_name?" do
    it "is true for known and false for unknown" do
      expect(described_class.valid_name?("kuala-lumpur")).to be(true)
      expect(described_class.valid_name?("atlantis")).to be(false)
    end
  end

  describe ".codes" do
    it "returns unique zone codes" do
      codes = described_class.codes
      expect(codes).to include("JHR01", "PHG07", "WLY01", "WLY02")
      expect(codes.uniq).to eq(codes)
    end

    # e-Solat's list on 1 January 2027.
    it "has the 69 zones JAKIM lists" do
      sizes = described_class.codes.map { |code| code[0, 3] }.tally
      expect(sizes).to eq("JHR" => 4, "KDH" => 7, "KTN" => 2, "MLK" => 1, "NGS" => 3, "PHG" => 7, "PLS" => 1, "PNG" => 1,
        "PRK" => 7, "SBH" => 9, "SGR" => 9, "SWK" => 12, "TRG" => 4, "WLY" => 2)
    end
  end

  describe ".nearest_zone" do
    it "returns a zone code and distance for KL coordinates" do
      code, dist = described_class.nearest_zone(3.139, 101.686)
      expect(code).to match(/\A[A-Z]{3}\d{2}\z/)
      expect(dist).to be_a(Float)
    end

    it "returns nil for invalid input" do
      expect(described_class.nearest_zone("abc", nil)).to be_nil
    end
  end

  describe ".nearest_in_zone" do
    # Shah Alam Seksyen 7. Shah Alam has no boundary polygon of its own — it
    # sits inside the Petaling district — so this is the coordinate Zone.detect
    # labels "Petaling" despite Shah Alam being a named SGR03 sub-location.
    let(:shah_alam) { [3.0700, 101.4900] }

    it "returns the closest sub-location of the zone" do
      location = described_class.nearest_in_zone("SGR03", *shah_alam)

      expect(location["location"]).to eq("Shah Alam")
      expect(location["state"]).to eq("Selangor")
    end

    it "still returns the neighbouring town when that one is closer" do
      # Petaling Jaya: ~4km from the Petaling centroid, ~12km from Shah Alam.
      expect(described_class.nearest_in_zone("SGR03", 3.1073, 101.6067)["location"])
        .to eq("Petaling")
    end

    it "never leaves the zone it was given" do
      # Klang is nearer to these coordinates than any SGR03 row, but it is SGR08.
      expect(described_class.nearest_in_zone("SGR03", 3.0449, 101.4455)["code"]).to eq("SGR03")
    end

    it "accepts string coordinates" do
      expect(described_class.nearest_in_zone("SGR03", "3.0700", "101.4900")["location"])
        .to eq("Shah Alam")
    end

    it "returns nil for an unknown code" do
      expect(described_class.nearest_in_zone("XXX99", *shah_alam)).to be_nil
    end

    it "returns nil for invalid coordinates" do
      expect(described_class.nearest_in_zone("SGR03", "abc", nil)).to be_nil
    end
  end

  describe ".find_in_zone" do
    it "finds a sub-location by name, ignoring case and surrounding space" do
      expect(described_class.find_in_zone("SGR03", " shah alam ")["location"]).to eq("Shah Alam")
    end

    it "returns nil when the name belongs to another zone" do
      expect(described_class.find_in_zone("JHR01", "Shah Alam")).to be_nil
    end

    it "returns nil for a name that is a state rather than a sub-location" do
      expect(described_class.find_in_zone("JHR01", "Johor")).to be_nil
    end

    it "returns nil for a blank name" do
      expect(described_class.find_in_zone("SGR03", nil)).to be_nil
      expect(described_class.find_in_zone("SGR03", "  ")).to be_nil
    end

    it "finds a row by a former spelling, under its current name" do
      expect(described_class.find_in_zone("KTN01", "kota bahru")["location"]).to eq("Kota Bharu")
    end

    it "applies a former spelling only in its own zone" do
      expect(described_class.find_in_zone("SWK03", "Terusan")["location"]).to eq("Trusan")
      expect(described_class.find_in_zone("SBH02", "Terusan")["location"]).to eq("Terusan")
    end
  end

  describe "FORMER_NAMES" do
    it "maps each former spelling to a current name in the same zone" do
      described_class::FORMER_NAMES.each do |code, names|
        names.each do |old, current|
          expect(described_class.all.any? { |l| l["code"] == code && l["location"] == current }).to be(true), "#{code}: #{current}"
          expect(described_class.all.any? { |l| l["code"] == code && l["location"] == old }).to be(false), "#{code}: #{old}"
        end
      end
    end
  end

  describe ".current_name" do
    it "returns the current spelling of a former name" do
      expect(described_class.current_name("KDH05", " Bandar Bahru ")).to eq("Bandar Baharu")
    end

    it "returns any other name stripped and unchanged" do
      expect(described_class.current_name("SGR01", " Shah Alam ")).to eq("Shah Alam")
      expect(described_class.current_name("SGR01", nil)).to eq("")
    end
  end

  describe ".current_zone" do
    it "moves a town JAKIM moved to another zone" do
      expect(described_class.current_zone("PHG02", " rompin ")).to eq("PHG07")
    end

    it "keeps the zone of any other town" do
      expect(described_class.current_zone("PHG02", "Kuantan")).to eq("PHG02")
      expect(described_class.current_zone("PHG07", "Rompin")).to eq("PHG07")
      expect(described_class.current_zone("SGR01", nil)).to eq("SGR01")
    end

    # JAKIM reused these codes on 1 January 2027.
    {
      [ "SGR01", "Shah Alam" ] => "SGR03", [ "SGR02", "Sabak Bernam" ] => "SGR06", [ "SGR03", "Klang" ] => "SGR08",
      [ "SWK01", "Terusan" ] => "SWK03", [ "SWK03", "Bintulu" ] => "SWK06", [ "SWK04", "Sibu" ] => "SWK08",
      [ "SWK02", "Belaga" ] => "SWK04", [ "SWK03", "Song" ] => "SWK07", [ "SWK03", "Kapit" ] => "SWK07",
      [ "SWK03", "Balingian" ] => "SWK08", [ "SWK05", "Bitangor" ] => "SWK09", [ "SWK08", "Kuching" ] => "SWK12", [ "SWK09", "Zon Khas" ] => "SWK02"
    }.each do |(code, town), current|
      it "moves #{town} from #{code} to #{current}, once" do
        expect(described_class.current_zone(code, town)).to eq(current)
        expect(described_class.current_zone(current, town)).to eq(current)
      end
    end
  end

  describe "FORMER_ZONES" do
    it "maps each moved town to a zone that now holds it, and out of its old one" do
      described_class::FORMER_ZONES.each do |code, towns|
        towns.each do |town, current|
          expect(described_class.find_in_zone(current, town)).not_to be_nil, "#{current}: #{town}"
          expect(described_class.find_in_zone(code, town)).to be_nil, "#{code}: #{town}"
        end
      end
    end
  end
end
