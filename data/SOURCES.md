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
- **Zone list:** <https://www.e-solat.gov.my>, fetched 2026-12-27.
