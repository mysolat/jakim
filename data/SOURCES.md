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

## Circles

JAKIM names these places but publishes no border, so `script/add_highlands.rb`
draws circles. **They are an estimate, not JAKIM's borders.** The site owner
approved the sizes on 2026-12-27, after a religious review, and those in Sarawak
on 2027-01-01.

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
| SWK01 | Bario | 3.74792, 115.46037 | 15 km |
| SWK01 | Bakelalan | 3.97763, 115.61952 | 5 km |
| SWK02 | Merapok | 4.95689, 115.50638 | 3 km |
| SWK08 | Igan | 2.82399, 111.71090 | 2 km |
| SWK11 | Meludam | 1.47655, 111.21334 | 5 km |

- A circle stops at the state border, except within 2 km of Genting Highlands
  and 1.5 km of Bukit Fraser. Both summits stand on the Selangor border.
- Where circles of two zones overlap, the nearer centre wins.
- JAKIM does not say whether Bukit Tinggi includes the resort.
- The circles come first in the file, because `Jakim::Zone.detect` returns the
  first match. The districts under them are not cut.
- The five Sarawak circles stop at every border of Sarawak, the Indonesian one
  too, and at the coast. Their centres are the towns in `Jakim::Location`.
- Other centres: © OpenStreetMap contributors, <https://www.openstreetmap.org/copyright>.
