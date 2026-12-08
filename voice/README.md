# VietVoice — nói tiếng Việt thành chữ (bản thử)

Giữ **⌥ phải**, nói, thả ra: chữ được dán vào ô đang gõ (bất kỳ app nào). Bấm phím khác khi đang
giữ thì huỷ. Tối đa 60 giây một lần. Nhận giọng bằng Whisper large-v3-turbo (MLX) chạy trên máy;
âm thanh không gửi đi đâu, file tạm xoá ngay sau khi chép.

```bash
make install
open ~/Applications/VietVoice.app
```

Cần chip Apple, `uv`, model `mlx-community/whisper-large-v3-turbo` đã có trong cache Hugging Face,
và hai quyền trong System Settings → Privacy & Security: **Microphone**, **Accessibility**.
App ký ad-hoc nên sau mỗi lần build lại phải cấp lại quyền Accessibility.

Gỡ: `make uninstall`.
