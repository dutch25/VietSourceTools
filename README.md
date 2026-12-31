# VietSourceTools

Lightweight `.dylib` addon (`arm64`, iOS `14.0+`) for **Paperback** — adds a floating **TTS Mini Player**, **Sentence Highlight**, **19 Ambient Themes**, **VieNeu-TTS Offline**, and **Sleep Timer** without modifying the IPA. Compatible with **TrollFools / TrollStore / ESign / Sideloadly**.

> **Scope / Phạm vi:** TTS & Sentence Highlight currently support **Novel (text) chapters only**. **Manga / Comic (image) reading** is not yet developed.

### Preview

| Compact | Expanded |
| :---: | :---: |
| <img src="assets/preview-compact.jpg?v=2.1.6" width="260" alt="Compact Mini Player"> | <img src="assets/preview-expanded.jpg?v=2.1.6" width="260" alt="Expanded Mini Player"> |

---

## English

### Features
- **Novel TTS Only:** Designed specifically for **Novel (text) chapters** in Paperback (Manga/Comic image chapters are not supported yet).
- **TTS Mini Player:** Draggable & expandable (`⤢`) with Google TTS, iOS Offline & downloadable **VieNeu-TTS v3** offline voices (`EN` / `VI`), `0.75x–3.0x` speed, `0.80x–1.20x` pitch, dedicated fallback (`Off / iOS / VieNeu`), `Wi-Fi / 4G / Offline` mode, and live `CPU / RAM / Thermal` telemetry.
- **Tap-to-Read & Highlight:** Long-press (`0.4s`) any sentence to start reading from that exact sentence, with live sentence highlight and continuous progress sweep.
- **19 Ambient Themes:** Synthesized in-memory (`0 MB` data) — rain, ocean, fireplace, lo-fi, piano, binaural, plus custom MP3 URL support.
- **Reader Utilities:** Auto-Read & Auto-Next Page, adjustable Sleep Timer, Keep Screen On, and WebView/URL cache cleaner.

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
- **Chỉ hỗ trợ đọc Novel (truyện chữ):** Tối ưu riêng cho trình đọc **Novel** của Paperback (**truyện tranh / manga dạng ảnh hiện chưa phát triển**).
- **Mini Player TTS:** Nút nổi kéo thả & mở rộng (`⤢`), giọng Google + iOS Offline + gói **VieNeu-TTS v3** offline (`VI` / `EN`), tốc độ `0.75x–3.0x`, cao độ `0.80x–1.20x`, chọn dự phòng (`Tắt / iOS / VieNeu`), chọn mạng `Wi-Fi / 4G / Offline` và theo dõi `CPU / RAM / Nhiệt độ` trực tiếp.
- **Chạm giữ đọc từ câu & Highlight:** Chạm giữ (`0.4s`) vào câu bất kỳ để đọc từ đúng câu đó, kèm thanh highlight chạy liên tục theo câu đang đọc.
- **19 Nhạc nền Chill:** Tổng hợp trong RAM (`0 MB` data) — mưa, sóng biển, lò sưởi, lo-fi, piano, binaural, hỗ trợ thêm link MP3 riêng.
- **Tiện ích đọc:** Auto Đọc & tự lật trang, hẹn giờ ngủ tùy chỉnh, giữ sáng màn hình, xóa cache WebView/URL.

### Cài đặt nhanh (TrollFools)
1. Tải `VietSourceTools.dylib` tại [**Releases**](https://github.com/dutch25/VietSourceTools/releases/latest).
2. Mở **TrollFools** → chọn **Paperback** → **Inject** `VietSourceTools.dylib`.
3. Mở lại **Paperback**: bấm nút **`VS`** (chạm 3 ngón để ẩn/hiện) hoặc chạm giữ trực tiếp vào chữ để đọc.
