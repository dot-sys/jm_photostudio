# jm_photostudio

Photo studio for RedM (VORP). A photographer opens a session at a `p_camera01x` camera (E), others step into the picture (R) and pose with the N menu. The photo is taken from the camera's view and given to the photographer as a `jm_photo` item. Using the item shows the photo in an 1899 frame; flip it to read the date and write a dedication on the back.

## Install

1. Run `server/sql/items.sql`.
2. Add an inventory image `jm_photo.png` to vorp_inventory.
3. `ensure jm_photostudio` after `vorp_core`, `vorp_inventory` (and `oxmysql` when storage is `mysql`).

## Config

| File | What |
|---|---|
| `config.lua` | Studios (position, heading, lens, stage, prop, blip), keys, formats and pose slots, photo look, viewer look, dedication rules, area blocking |
| `config_server.lua` | Prices (global and per studio), currency, job lock, item name, session time, date text, storage |
| `locale.lua` | All player text |

## Storage

`Config.Storage.type` picks where photos and dedications live. Keys are the photo id, and `<id>_back` for the dedication.

| Type | Where |
|---|---|
| `file` | `<folder>/<key>.txt` inside this resource |
| `mysql` | Table `Config.Storage.mysql.table` (created on start, needs oxmysql) |
| `http` | Another server. `PUT <url>` with the text body stores, `GET <url>` returns it. `%s` in the URL is the key. 2xx means success, anything else means missing or failed. The configured headers (e.g. an API key) are sent with every request. |

Photo bodies are JPEG data URLs (`data:image/jpeg;base64,...`), dedications are plain UTF-8 text.
