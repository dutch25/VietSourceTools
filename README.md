# VietSourceTools

Lightweight `.dylib` addon (`~269 KB`, `arm64`, iOS `14.0+`) for **Paperback** — adds a floating **TTS Mini Player**, **Sentence Highlight**, **19 Ambient Themes**, **Auto-Scroll**, and **Sleep Timer** without modifying the IPA. Compatible with **TrollFools / TrollStore / ESign / Sideloadly**.

### Preview

| Compact | Expanded |
| :---: | :---: |
| <img src="assets/preview-compact.jpg" width="260" alt="Compact Mini Player"> | <img src="assets/preview-expanded.jpg" width="260" alt="Expanded Mini Player"> |

---

## English

### Features
- **TTS Mini Player:** Draggable & expandable (`⤢`) with Google TTS & iOS Offline voices (`EN` / `VI`), `1.0x–3.0x` speed, `0.80x–1.20x` pitch, auto-retry + optional offline fallback, and `Wi-Fi / 4G / Offline` mode.
- **Tap-to-Read & Highlight:** Long-press (`0.4s`) any sentence to start reading from that exact sentence, with live sentence highlight and continuous progress sweep.
- **19 Ambient Themes:** Synthesized in-memory (`0 MB` data) — rain, ocean, fireplace, lo-fi, piano, binaural, plus custom MP3 URL support.
- **Reader Utilities:** Smooth Auto-Scroll + Auto-Next Page, adjustable Sleep Timer, Keep Screen On, and WebView/URL cache cleaner.

### Quick Install (TrollFools)
1. Download `VietSourceTools.dylib` from [**Releases**](https://github.com/dutch25/VietSourceTools/releases/latest).
2. Open **TrollFools** → select **Paperback** → **Inject** `VietSourceTools.dylib`.
3. Relaunch **Paperback**: tap the **`VS`** button (3-finger tap to hide/show) or long-press any text to start TTS.

### Build
```bash
chmod +x build.sh && ./build.sh
```

---

## Tiếng Việt

### Tính năng chính
- **Mini Player TTS:** Nút nổi kéo thả & mở rộng (`⤢`), giọng Google + iOS Offline (`VI` / `EN`), tốc độ `1.0x–3.0x`, cao độ `0.80x–1.20x`, tự retry chống lag + bật/tắt dự phòng iOS, chọn chế độ mạng `Wi-Fi / 4G / Offline`.
- **Chạm giữ đọc từ câu & Highlight:** Chạm giữ (`0.4s`) vào câu bất kỳ để đọc từ đúng câu đó, kèm thanh highlight chạy liên tục theo câu đang đọc.
- **19 Nhạc nền Chill:** Tổng hợp trong RAM (`0 MB` data) — mưa, sóng biển, lò sưởi, lo-fi, piano, binaural, hỗ trợ thêm link MP3 riêng.
- **Tiện ích đọc:** Tự cuộn & lật trang, hẹn giờ ngủ, giữ sáng màn hình, xóa cache WebView/URL.

### Cài đặt nhanh (TrollFools)
1. Tải `VietSourceTools.dylib` tại [**Releases**](https://github.com/dutch25/VietSourceTools/releases/latest).
2. Mở **TrollFools** → chọn **Paperback** → **Inject** `VietSourceTools.dylib`.
3. Mở lại **Paperback**: bấm nút **`VS`** (chạm 3 ngón để ẩn/hiện) hoặc chạm giữ trực tiếp vào chữ để đọc.
