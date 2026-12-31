# Sources of jakim.geojson

One feature per district, with the JAKIM zone code. JAKIM divides three
districts between two zones, and `script/split_districts.rb` cuts them.

| Cut | Zone | Outline | Source |
|---|---|---|---|
| Keratong, out of Rompin | PHG02 | Mukim Keratong, Bandar Muadzam Shah I and II | geoBoundaries |
| Chiku, out of Gua Musang | KTN01 | Mukim Relai, the one mukim of Daerah Chiku | geoBoundaries |
| Kuamut, out of Kinabatangan | SBH02 | State seat N.57 Kuamut | DOSM |

The Kuamut line is an approximation. JAKIM names Kuamut in SBH02, and Bukit
Garam, Sukau and Temanggong in SBH01, but publishes no line between them.

- **geoBoundaries** gbOpen MYS ADM3 (2021), CC BY 4.0, simplified and clipped.
  Source: Wikimedia Commons, geoBoundaries.
  <https://www.geoboundaries.org/data/snapshots/1c423398df24ddf6e730b116567d2181c9782778d0459c3f3b76ca2f9f12b6bc/gbOpen/MYS/ADM3/geoBoundaries-MYS-ADM3.geojson>
- **DOSM** electoral_1_dun, Department of Statistics Malaysia Open Data License,
  clipped. DOSM does not endorse this gem.
  <https://raw.githubusercontent.com/dosm-malaysia/data-open/main/datasets/geodata/electoral_1_dun.geojson>
- **Zone list:** <https://www.e-solat.gov.my>, fetched 2027-01-01.

## Highland circles

JAKIM names these places but publishes no border, so `script/add_highlands.rb`
draws circles. **They are an estimate, not JAKIM's borders.** The site owner
approved the sizes on 2026-12-27, after a religious review.

| Zone | Place | Centre | Radius |
|---|---|---|---|
| PHG06 | Genting Highlands, with Gohtong Jaya | 3.42368, 101.79340 | 4.5 km |
| PHG06 | Bukit Fraser | 3.71188, 101.73622 | 3 km |
| PHG05 | Genting Sempah | 3.35053, 101.79067 | 3 km |
| PHG05 | Janda Baik | 3.33174, 101.85763 | 3 km |
| PHG05 | Bukit Tinggi village | 3.34897, 101.82126 | 3 km |
| PHG05 | Bukit Tinggi resort | 3.40151, 101.83950 | 2.5 km |
| PRK07 | Bukit Larut | 4.86187, 100.79305 | 1.5 km |
| KDH07 | Gunung Jerai | 5.78713, 100.43474 | 1.5 km |
| SBH06 | Gunung Kinabalu | 6.07507, 116.55870 | 3 km |

- A circle stops at the state border, except within 2 km of Genting Highlands
  and 1.5 km of Bukit Fraser. Both summits stand on the Selangor border.
- Where circles of two zones overlap, the nearer centre wins.
- JAKIM does not say whether Bukit Tinggi includes the resort.
- The circles come first in the file, because `Jakim::Zone.detect` returns the
  first match. The districts under them are not cut.
- SWK01 (Bario, Bakelalan) and SWK02 (Merapok) have no polygon: JAKIM publishes
  no border. `Jakim::Zone.detect` answers SWK05 or SWK03 there.
- Centres: © OpenStreetMap contributors, <https://www.openstreetmap.org/copyright>.
