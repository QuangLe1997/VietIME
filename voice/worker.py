"""Tiến trình nhận giọng nói, giữ model trong bộ nhớ.

Vào (stdin, mỗi dòng): đường dẫn file PCM float32 mono 16 kHz.
Ra (stdout, mỗi dòng): JSON {"ready": true} một lần, rồi {"text": ...} cho từng file.
"""
import json
import os
import sys

out = sys.stdout
sys.stdout = sys.stderr  # thư viện in gì cũng không làm hỏng giao thức

os.environ["HF_HUB_OFFLINE"] = "1"  # chỉ dùng model đã có trên máy

import mlx_whisper  # noqa: E402
import numpy as np  # noqa: E402

MODEL = os.environ.get("VIETVOICE_MODEL", "mlx-community/whisper-large-v3-turbo")
TERMS = os.path.expanduser("~/Library/Application Support/VietVoice/terms.txt")
RATE = 16000
# Câu Whisper hay bịa ra khi chỉ có tiếng ồn.
FAKE = ("subscribe cho kênh", "đăng ký kênh", "cảm ơn các bạn đã theo dõi", "hẹn gặp lại các bạn")


def has_speech(a):
    """Cần ít nhất ~0,25 giây đủ to so với nền."""
    n = RATE * 30 // 1000
    if len(a) < RATE * 4 // 10:
        return False
    rms = np.sqrt(np.mean(a[: len(a) // n * n].reshape(-1, n) ** 2, axis=1))
    threshold = max(0.008, min(3 * np.percentile(rms, 10), 0.03))
    return int((rms > threshold).sum()) >= 8


def prompt():
    try:
        with open(TERMS, encoding="utf-8") as f:
            words = [w.strip() for w in f if w.strip() and not w.startswith("#")]
    except OSError:
        return None
    return "Trao đổi công việc: " + ", ".join(words) + "." if words else None


def transcribe(a):
    if not has_speech(a):
        return ""
    r = mlx_whisper.transcribe(a, path_or_hf_repo=MODEL, language="vi",
                               condition_on_previous_text=False, initial_prompt=prompt())
    text = r["text"].strip()
    if len(text) < 90 and any(f in text.lower() for f in FAKE):
        return ""
    return text


def send(obj):
    out.write(json.dumps(obj, ensure_ascii=False) + "\n")
    out.flush()


mlx_whisper.transcribe(np.zeros(RATE, np.float32), path_or_hf_repo=MODEL, language="vi")  # nạp sẵn
send({"ready": True})
for line in sys.stdin:
    try:
        send({"text": transcribe(np.fromfile(line.strip(), dtype=np.float32))})
    except Exception as e:  # lỗi một câu không được làm chết tiến trình
        send({"error": str(e)})
