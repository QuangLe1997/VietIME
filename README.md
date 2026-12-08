# VietIME — bộ gõ tiếng Việt Telex/VNI cho macOS

Bộ gõ InputMethodKit tự viết, ~600 dòng Swift, không phụ thuộc thư viện ngoài.

**Vì sao không lỗi như bộ gõ khác:** EVKey/OpenKey sửa chữ bằng cách gửi phím Backspace
giả rồi gõ lại; app Electron/Chrome/Telegram xử lý phím chậm nên hay nhân đôi hoặc mất chữ.
VietIME không gửi phím giả. Mặc định nó **gõ trực tiếp**: chèn chữ thật vào ô nhập, thêm dấu thì
thay cả từ theo vùng (`insertText(_:replacementRange:)`). Không có chữ tạm nên Enter trong
Telegram/Messenger gửi tin ngay. App nào không cho thay chữ theo vùng thì VietIME tự nhớ và
chuyển app đó sang **chữ tạm** (marked text: từ đang gõ là chữ tạm, hết từ mới chèn).

## Cài

Dán vào Terminal (macOS 12 trở lên, chip Apple hoặc Intel, không cần Xcode):

```bash
curl -fsSL https://raw.githubusercontent.com/QuangLe1997/VietIME/main/install.sh | bash
```

Rồi System Settings → Keyboard → Input Sources → Edit… → **+** → Vietnamese → **VietIME**.
Lần đầu chưa thấy thì đăng xuất/đăng nhập lại. Cập nhật: chạy lại lệnh trên.

App chưa ký bởi Apple, nên đừng tải `VietIME.zip` bằng trình duyệt (macOS sẽ chặn); lệnh trên tải
bằng `curl` nên không bị chặn. Tự build từ mã nguồn: `make install`.

Gỡ: `pkill -x VietIME; rm -rf ~/Library/Input\ Methods/VietIME.app` (hoặc `make uninstall`).

## Dùng

- **Mở VietIME.app** (Finder, Spotlight): app không có cửa sổ riêng; nó tự chuyển nguồn nhập sang
  VietIME và hiện một bảng nhỏ báo kết quả, tự đóng sau 6 giây.
- Telex: `s f r x j` dấu thanh, `z` xoá dấu, `aa ee oo` mũ, `aw ow uw` → ă ơ ư, `dd` → đ.
  `w` đứng riêng (`w` → ư, `nhw` → như) tắt sẵn để gõ web, what… không bị thành ư; bật trong menu.
  Khi bật, gõ `ww` trả lại chữ w.
- VNI: `1–5` dấu thanh, `0` xoá dấu, `6` mũ, `7` móc, `8` trăng, `9` đ.
- Gõ lặp để huỷ: `ass` → as, `aaa` → aa. **Esc** trả nguyên phím đã gõ của từ đang gõ.
- Từ không phải tiếng Việt (windows, class, hello) tự giữ nguyên. Từ tiếng Anh bị gõ lặp làm mất chữ
  (affect, coffee, possible) được trả lại nhờ từ điển có sẵn của macOS (`/usr/share/dict/words`).
  Từ tiếng Anh trùng âm tiết Việt (`mist` → mít, `bee` → bê) thì không đoán được: bấm **Esc** trước Space.
- **Chuyển Anh ↔ Việt:** bấm rồi thả **⌃⇧** (Control + Shift), mặc định. Đổi sang ⌘⇧ hoặc ⌥Z
  trong menu. Phím tắt chỉ tắt bỏ dấu, không đổi nguồn nhập (⌃Space của macOS thì đổi nguồn nhập).
- **Thanh menu:** chữ **V** (đang gõ Việt) / **E** (đang gõ Anh), bấm vào ra menu: bật/tắt tiếng Việt,
  Telex/VNI, phím tắt, kiểu bỏ dấu cũ/mới, tự khôi phục, gạch chân, ẩn/hiện chữ V/E.
  Chỉ hiện khi VietIME là nguồn nhập đang chọn. Menu này cũng có ở biểu tượng nguồn nhập của macOS.
- **Gõ trực tiếp (Enter gửi tin ngay)** bật sẵn. Tắt đi thì mọi app dùng chữ tạm (Enter ngay sau
  một từ trong Telegram sẽ xuống dòng). Tắt/bật lại cũng xoá danh sách app đã tự chuyển sang chữ tạm.

## Phát triển

```bash
make test    # engine (~1000 ca, gồm ~170 từ khó gõ 5 kiểu) + controller mô phỏng Telegram
make build   # build/VietIME.app (arm64 + x86_64, ký ad-hoc)
```

`Sources/VietEngine.swift` là phần xử lý thuần; `InputController.swift` nối với InputMethodKit.
Sau khi sửa code: `make install` (tự kill tiến trình cũ).
