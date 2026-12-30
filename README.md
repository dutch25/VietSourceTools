# VietSourceTools (Paperback iOS Addon `.dylib`)

Tweak / Addon `.dylib` siêu nhẹ (`~232 KB`, `arm64`, min iOS `14.0`, tương thích **TrollFools / TrollStore / ESign / Sideloadly**) giúp bổ sung trình đọc **Text-to-Speech (TTS)**, **19 Theme Nhạc Nền Chill**, **Auto-Scroll**, **Highlight theo câu**, **Hẹn giờ ngủ** và nhiều tiện ích ngay bên trong app **Paperback** mà không cần sửa IPA.

---

## Tính năng nổi bật

- **🔊 Mini Player TTS nổi (kéo thả, thu gọn / mở rộng `⤢`):**
  - **Giọng đọc mặc định mượt:** Dùng **Chị Google (Chuẩn & Nhẹ)** + tùy chọn giọng **Local iOS**.
  - **Tốc độ linh hoạt:** Mặc định **`1.5x`**, hỗ trợ chỉnh **`1.0x → 1.25x → 1.5x → 2.0x → 2.5x → 3.0x`** + thanh chỉnh **Cao độ (Pitch `0.80x – 1.20x`)**.
  - **🛡 Nút Dự phòng (Fallback):** Mặc định **BẬT** (chuyển sang iOS nếu rớt mạng). Tắt đi nếu muốn giữ nguyên giọng Chị Google và tự thử lại khi mạng lag.
  - **📡 Chế độ mạng:** `Chỉ Wi-Fi (4G → Offline)` · `Luôn Online (4G+WiFi)` · `Chỉ Offline`.
- **✨ TTS Karaoke Highlight (Cuộn theo chữ):**
  - Tự động gắn khung tô màu vào đúng `UIScrollView` của trình đọc (`NovelTextView` / `UITextView` / `WKWebView`), cuộn trang là highlight trượt theo chữ. Có công tắc Bật/Tắt trong menu `VS`.
- **🎵 19 Theme Nhạc Nền Chill & Relax (Tổng hợp trong RAM, 0 byte 4G):**
  - *Thiên nhiên:* Mưa Anime, Mưa Rào Xa, Mưa Rơi Lá Tre, Sóng Biển Đêm, Suối Chảy, Lò Sưởi Ấm, Rừng Đêm, Gió Núi Mùa Thu, Brown Noise.
  - *Nhạc Chill & Ngủ sâu:* Piano Đêm Khuya (Rhodes), Lo-fi Quán Đêm, Thành Phố Mưa Đêm, Space Drone, Music Box Sao Băng, 432Hz Delta Calm, Binaural 10Hz, Xuân Nhật Anime, Thu Vàng Hoài Niệm, Đêm Đông Tuyết Rơi.
  - Hỗ trợ **`🔗 Nhập Link MP3 Riêng...`** và tự động đồng bộ theme + `%` âm lượng mỗi lần mở app.
- **⏱ Hẹn giờ ngủ + ☀️ Giữ sáng màn hình + 📜 Auto-Scroll:**
  - Hẹn giờ `15m / 30m / 45m / 60m / Hết trang`; tự giữ sáng màn hình khi đọc và tự nhả khóa khi dừng hoặc hết giờ hẹn.
  - Auto-Scroll mượt `10–120 px/s` + Auto-Next Page chống lặp trang (`visitedPageSignatures`).
  - Thống kê trực tiếp: `🎧 MM:SS · X trang`.

---

## Cài đặt nhanh (TrollFools / iOS 14+)

1. Tải **`VietSourceTools.dylib`** từ mục [**Releases**](https://github.com/dutch25/VietSourceTools/releases/latest) (hoặc build từ source).
2. Mở **TrollFools** → chọn **Paperback** → **Inject** → chọn file `VietSourceTools.dylib`.
3. Mở lại **Paperback**:
   - Nút tròn **`VS`** xuất hiện ở góc phải dưới (kéo thả tùy ý; **chạm 3 ngón** để ẩn/hiện nút `VS`).
   - **Chạm giữ (`0.4s`)** vào bất kỳ đoạn văn nào trong trang đọc để bắt đầu đọc từ đoạn đó!

---

## Build từ Source (Linux / WSL2 + `theos-ios-toolchain`)

```bash
chmod +x build.sh
./build.sh
```

Output: `VietSourceTools.dylib` (`Mach-O 64-bit arm64`, signed with `ldid -S`).
