# Tauri apps

Tauri writes the `.exe` file properties from `tauri.conf.json` (no include mechanism), so copy these values:

```json
"bundle": {
  "publisher": "pBielli",
  "copyright": "© 2026 pBielli · pbielli.com · github.com/pBielli"
}
```

`publisher` becomes *CompanyName*, `copyright` becomes *LegalCopyright* (the line Explorer shows in Properties → Details).
In `Cargo.toml` set `authors = ["pBielli"]`.
